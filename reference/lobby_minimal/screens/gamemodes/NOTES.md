# Gamemodes — InkShot Minimal (temp) · plan notes (lm-gamemodes, 2026-10-29)

Plan only. Shared rules: `../../CONTRACT.md`. Decision ids `G1…` (★ = recommended, shown in the videos).

## 1. Today

**What the player sees** (live in WIP since 2026-10-20; not published): the hotbar **Gamemodes** button (and SPAWN, while
`SpawnAction = "Matchmaking"`) opens the user's Figma Gamemodes design 962:26 with the lime open wipe. Eight big art cards
land as ink splats (1.84 s), a party row (headshot + 3 "+" slots) and a version line sit under them, BACK bottom-left.

| Part | Live fact | Source |
|---|---|---|
| Template | `StarterGui.UI.GamemodesScreen`, gui `Version = "InkShotGamemodes"`, `Matchmaking = true` (the switch); 16:9 `Screen` board, 8 ImageButton cards with `ModeId` + `QueueId` | `matchmaking/build/gm/CHANGES.md` §2 |
| Parked | `Drafts.GamemodesScreen_PreMatchmaking` (Gun Game + TDM Join strip, 10-19) | same |
| Controller | `Client.Controllers.GamemodesController` (34,009 / 2471126069) + binder child `GamemodesScreen` (23,643 / 285405956) + `GamemodesModel` (11,142 / 472494936). **One binder, no Version dispatcher** (`binderModule()` returns `script.GamemodesScreen`) | `matchmaking/build/gm/code/GamemodesController.lua:204`, `:483` |
| Opening / Back | `LobbyController:OpenScreen("Gamemodes")` → LobbyFlow → UiScreens (Menu layer, DisplayOrder 45, open wipe); BACK → `LobbyController:Back()` (quick, no wipe) | `lobby_hud_new/build/CHANGES.md` row D1 |
| Cards → queues | 1v1 `Duels1v1`, 2v2 `Duels2v2`, 3v3 `Duels3v3`, 4v4 `Duels4v4`, Capture the Flag `QuickCaptureTheFlag`, Team Deathmatch `QuickTeamDeathmatch`, Free For All `QuickFreeForAll`; Ranked: none (locked "UNLOCKED AT LEVEL 100") | `matchmaking/build/CONTRACT.md` "Playlists" |
| Press | dip ×0.97 + lime ring + 9 drops → `MatchmakingController:Join(queueId)` → **the screen closes itself 0.25 s later** (quick Back); a refused Join keeps it up and the banner says why | `gm/CHANGES.md` §3 |
| In-queue | the searched card wears a **SEARCHING m:ss** chip + lime outline (only visible if you reopen the screen); everything else is on the **matchmaking banner** (`StarterGui.UI.MatchmakingScreen`, DisplayOrder 54): "2V2 · MATCHMAKING... · 0:12 · ✖", docks ×0.8 at the top while any menu is shown (B11) | `matchmaking/build/banner/CHANGES.md` |
| Search → match | Duels: `CompetitiveFill = "Bots"` → formed at once vs bots (Starter1v1…4v4 maps, Duel = one life a round, first to 3, 5:00). Arcade: ≤ 4 humans per server, bots fill to 8, **join-in-progress** into an open arcade match, else a new one at once (Tidewater), map vote at the end on arcade servers. `Found` → MATCH FOUND! → 3.0 s → teleport (banner TELEPORTING..., lime wipe, TeleportScreen) | `matchmaking/build/CONTRACT.md`, `map_voting/build/CHANGES.md` D1 |
| States the client gets | `MatchmakingController:GetState()` → `{ State, QueueId, StartedAt (server time), Reason }`; states Idle, Requesting, Searching, AddingBots, Starting (Solo), Found, Teleporting, Cancelled; `.StateChanged` signal; `:Join(queueId) -> boolean`, `:Leave() -> boolean`. Reasons: InRound, Deployed, MatchServer, Cooldown, TeleportRetry, TeleportFailed, Full, … (`MatchmakingModel.reasonText`) | `gm/CHANGES.md` §6, `banner/CHANGES.md` |
| Party / version | Party.Me = headshot, Invite1-3 → "Soon!" bubble; version line "v12544 (BETA) • United States • 31ms" — both **duplicate** what the lobby HUD already shows (party row above SPAWN, version line under the hotbar) | `gamemodes/build/CHANGES.md`, `kit/art/lobby_hud.jpg` |
| Gamepad | default = the 1v1 card (`LobbyController.Defaults["GamemodesScreen"]`) | `GamemodesModel.DefaultCard` |
| Spec | `ServerStorage.Tests.Lobby["GamemodesScreen.spec"]` 25 / 0 | `gm/CHANGES.md` §4 |

**UX problems seen** (live capture `lobby_hud_new/build/captures/live_gamemodes.jpg`, `gm/captures/*`):

1. **Wrong header:** the second header reads **COMPETITIVE** over cards tagged ARCADE; and the first "COMPETITIVE" holds
   Duels that are **vs bots for now** — neither header tells the truth.
2. **No rules / no facts:** a card shows a name and a slogan ("Team up with a friend!"), never the team size of the
   arcade modes, that bots fill seats, that arcade drops you into a match in progress, the map, or that Duels are rounds.
3. **The press does two things at once:** one click queues *and* the screen vanishes 0.25 s later — no confirm, no undo
   in place, the only proof is the banner landing elsewhere.
4. **In-queue state lives elsewhere:** time + ✖ are on the banner; the screen's own SEARCHING chip is 142 × 22 design px
   and overlaps the card titles (`gm/CHANGES.md` §6). Switching modes while searching is invisible until you press.
5. **Ranked lock** says "UNLOCKED AT LEVEL 100" (past tense, no "you are level N").
6. **Party row + "+" slots** are dead ends ("Soon!") and repeat the lobby HUD's party row; the version line repeats the HUD's.
7. **Motion:** 1.84 s of splat entrance before the cards settle; hover = lift + ×1.04 + yellow title; SoonBubble shakes a
   330 × 436 card ±10°. Heavy for a menu you open every match.
8. **Phone:** no scale-up; card subtitles are tiny on a 390 pt tall phone (`gamemodes/build/CHANGES.md` "Not done").
9. **Art weight:** 39 uploaded pictures for one menu (preload cost); none of it carries information.

## 2. What changes

**Goals**

1. One list of modes, **grouped by what they really are**: ARCADE (drop in, bots fill) · DUELS (rounds, vs bots for now)
   · RANKED (locked). Fixes the COMPETITIVE header.
2. Each mode = one row (name, team size, one-line rule) and one detail panel (rules + facts in words).
3. **One primary action: Play.** It queues; the screen **stays open** and shows the in-queue state in place.
4. In-queue state = clock (server time, the banner's clock) + **Cancel**, in the panel *and* on the mode's row;
   it survives closing the screen: the lobby's banner (unchanged) takes over on close, and reopening shows the same clock.
5. Switching mode while searching is said in words ("Switch to 2v2") before you press.
6. Ranked: lock glyph + the condition in words + your level + a thin bar.
7. Text-first, no art; minimal motion from the kit (K1–K10); phone + gamepad first-class.

**Kept**

| What | Why |
|---|---|
| The 8 modes, their `QueueId`s, Ranked locked at level 100 | owner picks 10-20/21; no server work |
| `MatchmakingController` API (`Join` / `Leave` / `GetState` / `StateChanged`) | everything the screen needs already exists |
| The matchmaking banner (look, motion, dock, ✖) | not a lobby frame; owns the in-queue state while no menu is open |
| Teleport / arrival screens, MATCH FOUND → 3.0 s → teleport | gameplay side, out of scope |
| Hotbar Gamemodes button; SPAWN opens Gamemodes (`SpawnAction`); the map vote still opens from the button during a lobby vote | lobby HUD unchanged (D1) |
| `Matchmaking = false` switch, `LobbyController:Back()`, `LobbyController.Defaults` registration | rollback + gamepad plumbing |

**Dropped**

| What | Why |
|---|---|
| Art cards (39 pictures), splat entrance, lime press splash, yellow hover title, SoonBubble on cards | minimal style; no information in them |
| Auto-close 0.25 s after a queue press | replaced by the in-screen queue state (G4) |
| Party row + invite "Soon!" slots | parties are not built (matchmaking D14 "later"); the lobby HUD keeps its own party row (G9) |
| Version line | the lobby HUD already shows it under the hotbar (G10) |
| SEARCHING chip on art cards | replaced by the row status + panel block |
| The second "COMPETITIVE" header | the bug |


## 3. Layout (1920 × 1080, canvas px — as rendered in the videos)

Shell (kit): `‹ Back` (64, 34), Title **Gamemodes** 40 Bold; coin / gem chips top-right (read-only); 1 px divider at
y 112; key hints bottom-right (y 1000–1048). **No tabs** on desktop (G1): all eight modes fit in one column.

| Part | x | y | w | h | Content |
|---|---|---|---|---|---|
| Section label ARCADE | 64 | 136 | 760 | 24 | Label 13 caps `--t2` + Small `--t3` "Drop in · bots fill the empty seats" |
| Rows CTF / TDM / FFA | 64 | 168 / 252 / 336 | 760 | 76 | card `--s1` r 12, 8 gap |
| Section label DUELS | 64 | 436 | 760 | 24 | "Rounds · one life each · vs bots for now" |
| Rows 1v1 / 2v2 / 3v3 / 4v4 | 64 | 468 / 552 / 636 / 720 | 760 | 76 | |
| Section label RANKED | 64 | 820 | 760 | 24 | "Season 1" |
| Row Ranked | 64 | 852 | 760 | 76 | lock glyph, name `--t2`, "Reach level 100 to unlock", right "Level 100" |
| · row icon / name / rule | +24 / +64 / +64 | +26 / +13 / +44 | | | icon 24 `--t2`; name H3 22; rule Small 15 `--t2` |
| · row right side | right −20 | centred | | | status ("● 0:12" accent dot + clock, or "✓ Found") then the size chip (Arcade only: "4v4", "8 players"; a Duel's name is its size) |
| Detail panel | 856 | 136 | 1000 | 832 | `--s1`, r 16, padding 48 → inner x 904, w 904 |
| · section label | 904 | 184 | | 16 | "ARCADE" / "DUELS" / "RANKED · SEASON 1" |
| · name | 904 | 208 | | 48 | Title 40 |
| · rule | 904 | 268 | 820 | ≤ 2 lines | Body 18 `--t2` |
| · facts | 904 | 358 | 904 | 4 × 60 | key Small `--t3` (180 wide) + value Body `--t1`; 1 px `--line` rules |
| · "When you press Play" | 904 | 648 / 684 | 904 | 24 + 48 | Label + 3 numbered steps (G12) |
| · note line | 904 | 816 | 904 | 24 | Small `--t3` (or `--danger` for a refusal) |
| · action | 904 | 864 | 904 | 56 | Play (primary, full width) ⇄ in-queue block (spinner, "Searching TDM 0:12", Cancel 48 secondary) ⇄ Match found (accent outline) |
| · Ranked lock (instead of facts) | 904 | 358 | 904 | 72 | badge 72 `--s2` + lock; "Reach level 100 to unlock Ranked." H3; "You're level 23 · 77 levels to go"; bar 600 × 8 (`--s3`, fill accent) |
| Toast | centre | bottom 44 | auto | 56 | K7, clear of the panel and the footer hints |

**Phone** (kit phone canvas 1097 × 507 shown ×1.75; content box 57, 84, 983 × 411) — `stills/gamemodes_phone.jpg`:

| Part | x | y | w | h | Change from desktop |
|---|---|---|---|---|---|
| Section tabs Arcade · Duels · Ranked | 57 | 84 | 400 | 48 | replaces the section labels (8 rows don't fit 411 px at a 44 pt touch height) — K3 |
| Rows (≤ 4 per section) | 57 | 144 + 68 i | 400 | 60 | name + chip + status only (no rule line) |
| Panel | 473 | 84 | 567 | 411 | padding 24; name H2 28; rule Body 18; **3 facts** (short wording, no Map); no steps, no note line |
| Action | 497 | 415 | 519 | 56 | Play / block ("Searching 0:07" + Cancel) / Found |

Key hints hidden (touch). Smallest text on phone = 15 px fact keys (≈ 11.5 pt; everything the player acts on ≥ 18 px ≈ 14 pt).

## 4. Walkthrough (`videos/gamemodes_tour.mp4`, 26.8 s)

| t (s) | Step |
|---|---|
| 0–0.5 | The lobby (live HUD), still. |
| 1.1 | Cursor clicks the hotbar **Gamemodes** button (1117, 985). K1 open: HUD out, blur + scrim, top bar, rows stagger, panel. Default selection **Team Deathmatch** (first open, G7). |
| 2.8 / 4.0 | **Capture the Flag**, **Free For All**: the panel's rule + facts change (K6 + K3 fade/shift). |
| 5.4 / 6.6 | **1v1**, **2v2**: Duels facts — "You vs a bot, for now", "One life per round · first to 3", "Starter Arena 2v2". |
| 7.9 | **Ranked**: lock, "Reach level 100 to unlock Ranked.", "You're level 23 · 77 levels to go" + bar; "Locked · level 100" button. |
| 9.3 | Click the locked button → K9 deny (shake + the note flashes red). |
| 10.7 / 12.0 | **Team Deathmatch** → **Play** (K5). The action area becomes "Searching Team Deathmatch 0:00…", Cancel; the TDM row shows "● 0:01". Footer adds `C Cancel search`. |
| 14.6 | Click **2v2** while searching: note "● Searching Team Deathmatch · 0:02", primary **Switch to 2v2** (hovered, not pressed). |
| 17.0 / 18.0 | Back to TDM → **Cancel** → Play returns; toast "Search cancelled" (K7). |
| 19.8 / 20.9 | **2v2** → **Play** → Searching 0:00 → 0:02. |
| 23.2 | **Match found** (accent outline, "Starter Arena 2v2"); Cancel gone; the 2v2 row "✓ Found". |
| 24.4 | +1.2 s: the screen closes (K2) (G5); in the game today's banner TELEPORTING…, lime wipe and teleport screen follow (unchanged, out of scope). |
| 26.3–26.8 | The plain lobby, no cursor, no caption (for the lead's joined tour). |

## 5. States

| State (MatchmakingController `State`) | Row | Panel action area | Footer |
|---|---|---|---|
| No search (Idle / Cancelled) | selected `--s3` + accent ring | note "Takes a few seconds. You can walk around the lobby while it searches." + **Play** | Choose · Play · Back |
| Requesting → Searching (this mode) | "● 0:12" (accent dot, clock = server now − `StartedAt`, the banner's clock) | note "Keeps searching if you close this screen. The lobby banner shows it." + block: spinner, **Searching Team Deathmatch 0:12**, **Cancel** | + `C` / `X` Cancel search |
| Searching, another mode selected | searched row keeps "● 0:12" | note "● Searching Team Deathmatch · 0:12" + **Switch to 2v2** (one `Join` switches; the server's Requeued, banner B10) | same |
| Starting (Solo; Studio `DevSolo` only) | "● Starting" | block "Starting…" (no clock), Cancel | same |
| AddingBots (`CompetitiveFill = "BotsAfter"` only; never today) | dot + clock | block "Adding bots 0:20" + Cancel | same |
| Found / Teleporting | "✓ Found" | accent block **Match found** + map; note "Teleporting to the match server…"; no Cancel. Other modes: Play disabled, note "Match found for 2v2. Teleporting…" | Choose · Back |
| Searching + Reason `TeleportFailed` | dot + original clock | note "Couldn't join the match server. Searching again with your time kept." + block + Cancel | Cancel shown |
| Refused (`:Join` false, or Reason Cooldown / Full / MatchServer / InRound …) | — | Play stays; K9 on Play; one `--danger` note from `MatchmakingModel.reasonText` ("Wait a moment, then try again."), clears after 2.2 s (the banner's timing) | — |
| Locked (Ranked) | lock glyph, `--t2` / `--t3` | lock block + level bar; disabled **Locked · level 100** (1 px `--line2` border on the panel); note "Level up by playing any mode." | — |
| Matchmaking off (`Matchmaking = false` or no MatchmakingController) | rows normal | disabled **Play**; note "Matchmaking is off right now. Try again later." | — |
| Not bound yet / loading | — | the screen never opens before the binder binds (as today: inert until UiScreens binds) | — |
| On a match server | — | the lobby (and this screen) is off there (`ServerRole = "Match"`, LobbyController 198) | — |

Every state is on one sheet: `stills/gamemodes_states.jpg`.

## 6. Input

| Input | Action |
|---|---|
| Mouse | hover row / button K4; click row = select (panel follows); **double-click row = Play** (G17); Play / Switch / Cancel buttons; `‹ Back` |
| Touch | tap row = select; tap section tab (phone); Play / Cancel (56 px ≈ 43 pt); `‹ Back` 44 px |
| Keyboard | ↑ / ↓ = move selection (across sections); **Q / E = previous / next section**; **Enter = Play** (or Switch); **C = Cancel search** (hint only while searching); Backspace = Back (Esc stays Roblox's menu) |
| Gamepad (`videos/gamemodes_gamepad.mp4`, `stills/gamemodes_pad.jpg`) | **Default = the searched mode, else the last mode you queued this session, else Team Deathmatch** (G7), registered in `LobbyController.Defaults["GamemodesScreen"]`; D-pad ↑ / ↓ walks the 8 rows (focus = selection, the panel follows; ↓ from 4v4 → Ranked, ↑ from CTF stays); **LB / RB = previous / next section's first row**; **A = Play** the focused mode (Switch while another searches; deny on Ranked); **X = Cancel search**; B = Back. Focus look = K6 accent ring. Focus never enters the panel (its one action is A / X) (G16). Opening from the pad: SPAWN (X, while `SpawnAction = "Matchmaking"`) or the hotbar button |

## 7. Motion (kit vocabulary only)

| Id | Trigger | What moves | ms | Easing |
|---|---|---|---|---|
| GM1 | open (hotbar / SPAWN) | K1: HUD out, blur 12 + scrim .78, top bar, section labels + rows + panel stagger 30 ms (first 6 groups) | 180 / 220 | out-cubic |
| GM2 | close (Back, or Found + 1.2 s) | K2: content fade + y +8, scrim out | 140 | in-cubic |
| GM3 | hover row / button | K4: row fill `--s1 → --s2`; button lift −2 px | 120 | out-quad |
| GM4 | select row (click / D-pad / LB RB) | K6: accent ring + `--s3`; panel body fades in with a 12 px shift in the list's direction (K3's content part) | 120 / 150 | out-quad / out-cubic |
| GM5 | press Play / Switch / Cancel | K5 | 80 + 120 | out-quad |
| GM6 | action area changes (Play ⇄ Searching ⇄ Switch ⇄ Found) | fade in | 120 | out-quad |
| GM7 | searching | spinner turns (the one allowed loop, 1 turn/s); the clock text changes each second (no punch) | — | linear |
| GM8 | Cancel done | K7 toast "Search cancelled" (bottom 44) | 200 / 2400 / 200 | out-cubic |
| GM9 | locked / refused press | K9: ±6 px shake on the button + note `--danger` 1.2 s | 240 | linear |
| GM10 | phone section tab | K3 | 200 / 150 | out-cubic |
| GM11 | hand-off | close → today's banner lands 0.17 s after the screen hides (its own B1, unchanged); reopen → the banner fades out (its own motion) instead of docking (G6) | — | — |

Sounds (D8): UiOpen / UiClose, UiHover on rows, UiClick on select, **UiConfirm on Play / Switch**, UiBack on Cancel and
Back, UiError on deny. The SPAWN splat wipe is off for this frame (lead D2).

## 8. Build outline (when the user says build — lead step B2)

No server work, no new remotes. Everything rides on today's `GamemodesController` + `MatchmakingController`.

| Part | What | Where |
|---|---|---|
| Tokens + builders | `ReplicatedStorage.Shared.Config.MinimalStyle`, `Client.UI.MinimalKit` (lead B0) | shared |
| Template | a code-built `Minimal` Frame **inside the existing `StarterGui.UI.GamemodesScreen`**, next to today's `Screen` board (G18): `Top {Back, Title, Currency}`, `List {SecArcade, SecDuels, SecRanked, Rows {CaptureTheFlagCard, TeamDeathmatchCard, FreeForAllCard, Duel1v1Card, Duo2v2Card, Trio3v3Card, Squad4v4Card, RankedCard}}` (each row a TextButton with today's `ModeId` / `QueueId` attributes and `{Icon, Name, Rule, Status {Dot, Clock}, Chip}`), `Tabs` (phone), `Panel {Section, Name, Rule, Facts {F1–F4 {Key, Value}}, Steps {S1–S3}, Lock {Badge, Text, Sub, Bar {Fill}}, Note, Action {Play, Block {Spinner, Text, Clock, Cancel}, Found}}`, `Hints`, `Toast`. Built by `template_minimal.lua` through MinimalKit; Scale units, anchors 0.5 / 0.5, no full-screen Active frame, UIScale for phones; `Visible = false` | `StarterGui.UI.GamemodesScreen.Minimal` |
| Dispatcher | `binderModule()` (today returns `script.GamemodesScreen`, `GamemodesController.lua:204`) picks by **`LobbyStyle`** (lead D6, attribute on LobbyController; a gui attribute `Style` overrides for one screen): `"Minimal"` → new child **`GamemodesMinimal`** (binds `gui.Minimal`, hides `gui.Screen`), else **`GamemodesScreen`** (V1, today's board). Same `bind(gui, actions)` API | `Client.Controllers.GamemodesController` |
| New binder | `GamemodesMinimal`: `bind`, `SetSearching` (V1 compat), **`SetMatchmaking(state, serverNow)`** (full `{State, QueueId, StartedAt, Reason}`), **`SetLevel(n)`**, `SetInputMode(kb / pad / touch)`, `Select(cardName)`, `Step(dt)` (clock + spinner), `StayOpen = true` | `…GamemodesController.GamemodesMinimal` |
| Controller edits | (1) the dispatcher; (2) skip the quick Back after a queue when `binder.StayOpen` (today `QueueBack` 0.25 s; switch `BackAfterQueue = true` brings it back, G4); (3) feed `SetMatchmaking` from `GetState()` on `StateChanged` + the 4 Hz tick (both exist); (4) `ACTIONS.Cancel` → `MatchmakingController:Leave()`; (5) Found / Teleporting while shown → `:Back()` after **`FoundHold = 1.2`** s (G5); (6) gamepad default = the searched card, else `lastQueued` (session), else `TeamDeathmatchCard` (G7); (7) ContextActionService while shown: `C` / `ButtonX` = Cancel, `Q` / `E` / `ButtonL1` / `ButtonR1` = section, `Return` = Play; double-click = Play (two Activated ≤ 0.35 s); (8) level from `PlayerDataSync`'s ProfileView (as the Profile screen reads it) → `SetLevel` | same |
| Model | `GamemodesModel.Minimal = { Sections, Modes (texts, facts, steps), FoundHold = 1.2, DefaultCard = "TeamDeathmatchCard" }`; pure **`actionState(selected, state, serverNow, flags) -> { Key, Clock?, Other?, Reason? }`** (play / searching / switch / found / busy / failed / refused / locked / off / starting) | `…GamemodesController.GamemodesModel` |
| Banner | one edit: a `MatchmakingScreen` attribute **`HideUnder = "GamemodesScreen"`** — while a listed screen is shown the banner hides instead of docking (B11), and lands (B1) when that screen hides (G6); `""` = today's dock everywhere | `Client.Controllers.MatchmakingController` (+ `Banner` binder) |
| Data read | `MatchmakingController:Join / Leave / GetState / StateChanged`; `MatchmakingModel.reasonText(reason)`; PlayerDataSync ProfileView `Level`; coins / gems as the kit shell reads them; `QueueConfig.Playlists` **only in the spec** (G13) | — |
| Specs | `Lobby/GamemodesScreen.spec` + a **Minimal** group: the frame (8 rows with ModeId / QueueId, Ranked without, anchors 0.5, no full-screen Active, Visible false in the template); `actionState` for every row of §5; facts match `QueueConfig.Playlists` (team size, `MaxHumans`, `JoinInProgress`, `MapPool`); controller: select → panel, Play → `Join(queueId)` and **stays shown**, the clock from `StartedAt`, Switch label + one Join, Cancel → `Leave` + toast, Found → Back after 1.2 s, refused → reason note, Ranked never calls Join, `Matchmaking = false` → Play disabled, default card rules, `LobbyStyle = "Current"` → V1 binds as today. `Lobby/Matchmaking.spec`: `HideUnder` hides / lands. `UIKit/Contracts`: unchanged (same screen name) | `ServerStorage.Tests.Lobby` |
| Rollback | **`LobbyStyle = "Current"`** (all lobby frames, lead D6) → V1 binder on today's board, banner docks as today. Per screen: GamemodesScreen `Style = "Current"`; `BackAfterQueue = true`; MatchmakingScreen `HideUnder = ""` | — |

Order inside B2: model + spec → binder + template (Edit-mode preview at 11 sizes) → controller edits → banner
`HideUnder` → filtered specs (Lobby/GamemodesScreen, Lobby/Matchmaking, Lobby/LobbyFlow, UIKit) → the lead's swap + playtest
(gamepad, phone, a real queue → Found → teleport → return lands on the lobby, not this screen).

## 9. Decisions (★ = recommended, shown in the videos)

| Id | Question | ★ Pick | Alternative(s) |
|---|---|---|---|
| G1 | How modes are shown | ★ one list (8 rows) + one detail panel with rules and facts in words; one Play button | a card per mode with its own Play (one click, today's speed, less info) · tabs Arcade / Duels / Ranked on desktop too |
| G2 | Section names | ★ **ARCADE** (drop in, bots fill) · **DUELS** (rounds, vs bots for now) · **RANKED** — fixes the second "COMPETITIVE" header | keep "COMPETITIVE" for 1v1–4v4 + Ranked and fix the second header to "ARCADE" |
| G3 | Order | ★ Arcade first (quickest to get into), then Duels, then Ranked | Duels first (today's order) |
| G4 | After Play | ★ the screen **stays open** and shows the search in place (clock + Cancel); closing keeps searching. **Reverses the 2026-10-20 pick** (matchmaking PLAN §4 / mm-gm: the screen closes 0.25 s after a queue press), behind `BackAfterQueue` | today's auto-close (the banner is the only in-queue view) |
| G5 | At Match found | ★ "Match found" for 1.2 s, then the screen closes so today's TELEPORTING / wipe / teleport screen play over the lobby and the return lands on the lobby | stay open under the wipe |
| G6 | The banner while Gamemodes is open | ★ hidden (the screen shows the same state; no duplicate); it lands when the screen closes. **Narrows the 2026-10-20 pick D8 / B11** (dock ×0.8 over every menu) for this one screen, behind `HideUnder` | dock as today |
| G7 | Default selection / gamepad focus | ★ the searched mode, else the last mode you queued this session, else Team Deathmatch. **Changes the 2026-10-20 default** (`GamemodesModel.DefaultCard = "Duel1v1Card"`) | always 1v1 · always the first row |
| G8 | Primary label | ★ "Play" (and "Switch to 2v2" while another mode searches) | "Find match" · "Queue" |
| G9 | Party row (headshot + 3 "Soon!" slots) | ★ dropped here; parties aren't built (matchmaking D14 "later") and the lobby HUD keeps its party row | a one-line "Party: just you · invites coming soon" |
| G10 | Version / ping line | ★ dropped (the lobby HUD shows it under the hotbar) | small `--t3` line at the footer's left |
| G11 | Ranked | ★ lock + "Reach level 100 to unlock Ranked." + your level + bar; no Play | today's "Unlocked at level 100" text only · hide Ranked until level 90 |
| G12 | "When you press Play" 3 steps in the panel | ★ yes (says a teleport happens and how it ends) | no (shorter panel) |
| G13 | Where the facts come from | ★ text in `GamemodesModel.Minimal`, checked against `QueueConfig.Playlists` by the spec | formatted from `QueueConfig` at run time |
| G14 | Live counts (players searching, open arcade matches, current round) | ★ none for now: with bots every search is a few seconds, and the client has no such data (it would need new server work) | a server `QueueInfo` broadcast later (open arcade matches, humans in each, time left) |
| G15 | Phone | ★ section tabs + up to 4 rows + the panel (3 facts, no steps) | one scrolling list |
| G16 | Gamepad | ★ focus = selection, A = Play, X = Cancel, LB / RB = sections | A selects, a second A on Play queues |
| G17 | Mouse shortcut | ★ double-click a row = Play | none |
| G18 | Build shape | ★ the minimal frame inside the same `GamemodesScreen` ScreenGui; the dispatcher follows `LobbyStyle` (no template swap, no-code rollback) | a separate ScreenGui swapped in (`swap.lua` / `rollback.lua`) |

Open questions for the user / lead: (a) G4 + G6 together change the 10-20 hand-off — fine to show the search in the
screen and hide the banner there? (b) the Ranked line needs a real level source on the client — PlayerDataSync's
ProfileView is the assumption (the Profile screen uses it); (c) "Season 1" stays in the Ranked label only because
today's card says it.

## 10. Videos + stills

| File | Length | Shows |
|---|---|---|
| `videos/gamemodes_tour.mp4` (+ `.jpg` poster) | 26.8 s | **main**: lobby → hotbar Gamemodes → browse Arcade / Duels → Ranked locked + deny → Play TDM → searching → Switch label on 2v2 → Cancel + toast → Play 2v2 → Match found → closes → lobby (first / last 0.5 s plain lobby) |
| `videos/gamemodes_handoff.mp4` (+ poster) | 19.6 s | Play 2v2 → Back while searching → today's banner (labelled stand-in, same clock) → reopen: the banner steps aside, the 2v2 row + panel show the same clock → Switch to 3v3 (clock restarts) → Back → banner reads 3V3 |
| `videos/gamemodes_gamepad.mp4` (+ poster) | 12.6 s | SPAWN (X) opens → default focus TDM → D-pad ↓ ↓ → RB / LB sections → A plays 2v2 → X cancels → B back |
| `stills/gamemodes_phone.jpg` | — | phone, Duels tab, 2v2 searching 0:07 |
| `stills/gamemodes_phone_ranked.jpg` | — | phone, Ranked locked |
| `stills/gamemodes_pad.jpg` | — | gamepad focus on 2v2 while TDM searches ("Switch to 2v2", pad hints with X Cancel) |
| `stills/gamemodes_states.jpg` | — | the action area in all 8 states |
| `stills/gamemodes_ranked.jpg` | — | desktop Ranked locked |

Sources: `record.html` + `gamemodes.js` (kit page; `?demo=<name>`), `art/banner_standin.png` (today's banner from
`matchmaking/build/banner/captures/banner_states.jpg`, mode + clock masked and redrawn).
