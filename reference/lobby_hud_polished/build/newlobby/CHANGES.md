# The new lobby (NewInkShot 2214:2094): LIVE in WIP (2026-11-18)

The requests:
- "Redesign the HUD matching the new lobby design (See Image)", answered "Lobby HUD in the game".
- "Build it", then "Change the fonts within the Lobby to be "Luckiest Guy"".
- "The WIP place is open, build it".
- "Please carry on, but hold off in implementing 1. Missions/tasks 2. Settings only do the LobbyHUD".

The plan is `../../PLAN.md` §15. Every ★ was built: Q-D1–Q-D12, with Q-D6 your own call (every lobby text in Luckiest
Guy). **Not touched:** the TASKS / Missions page and the Settings screens. Their plans are separate and nothing of
them is built. **Nothing was published.**

## What is live

`StarterGui.UI.LobbyScreen` is now the new lobby. It was built from the live 11-13 lobby by `tools/build_newlobby.lua`
into `Drafts.LobbyScreen_NewLobby`, then swapped in by `swap_newlobby.lua`. The white PLAY + Missions Panel lobby is
parked as `StarterGui.UI.Drafts.LobbyScreen_PolishedMissions`. The screen's name and the screen count are unchanged.

The Matching Bar (`UI.MatchmakingScreen`) is the same screen with Luckiest Guy text and the Luckiest Guy ✖. Its gui has
`TextFont = "Luckiest"`, and the old fonts and image are kept in `*Before` attributes for the rollback.

| Decision | Built |
|---|---|
| Q-D1 which 3 quests | the 2 closest dailies + the closest weekly, by the Missions Panel's rule (`HudMissions.top`); `HudQuests.pick` |
| Q-D2 a row's click | opens the Missions page (`actions.Open("Pass")` through the same path as VIEW ALL) |
| Q-D3 party squares | kept, right of the bigger PLAY (`Party` at x (1117.44 + 15 + 53) / 1920, y 880.28 / 1080) |
| Q-D4 PLAY's size | gui `SpawnSize = 1.25` |
| Q-D5 coins / gems | `CurrencyScale` 0.8 kept |
| Q-D6 fonts | gui `TextFont = "Luckiest"` + `LabelFont = "Luckiest"`: every text in the lobby, the Matching Bar, the status line, the top bar's tips, the "Soon!" bubbles, "+250" and the party-leader bubble |
| Q-D7 PLAY's press ink | its own green #04FF98 |
| Q-D8 gift icon | decoration: pops in with the rows, wiggles when a quest is done |
| Q-D9 Missions Panel ◀ / ▶ setting | left as is (unused) |
| Q-D10 phone size | gui `QuestsPhoneSize = 1.45` (`QuestsSize = 1.25` elsewhere) |
| Q-D11 long quest text | one line: shrinks to 13 px, then "…" |
| Q-D12 capitals | each text keeps its own case |

The motion is §15.6 as data in `HudQuests.Motion`:
- **Q1 (the lobby opens):** after the bar, the panel slides in from −400 px. The rows drop in 35 ms apart, each bar
  fills from what you last saw, and the gift pops.
- **Q2 / Q3:** back from a menu, the panel pops. On PLAY or a match, it slides out.
- **Q4 (progress):** the bar grows, the count pops, a soft white flash.
- **Q5 (a quest is done):** a white flash, a punch, 8 cyan drops, and the gift wiggles ±8°.
- **Q6:** the rows glide to new slots.
- **Q7:** a new day dries the dailies and drops the new ones in.
- **Hover / pad focus:** up 2 px, ×1.03, one shine pass through the row's own shape. Figma's colours stay.
- **Click:** a press pop, the pink splat at the row's left end, then the quests page: TASKS since 11-19, with the
  clicked quest selected (TASKS D28, section below).
- **PLAY:** today's PLAY motion, with the shine running through the plate's own shape and the press ink in its green
  #04FF98. A press opens SELECT A MODE.

## Code (checksum = (h*31+byte) % 2^32; every push verified both ways, every module compiles)

| Module (Studio) | Bytes | Checksum | What |
|---|---|---|---|
| `LobbyController.Screens.LobbyScreen.HudQuests` | 42934 | 3174393258 | NEW: the Quest Progress binder, same interface as HudMissions (Step, Inspect, Pad, Destroy). 11-19: TASKS D28 (section below), was 39657 / 4164688465 |
| `…LobbyScreen.HudPolished` | 119089 | 1509388510 | was 117133 / 2898045874. 11 edits: hosts HudQuests when the template has `Screen.Quests` (else HudMissions), Inspect `Panel`, LabelFont "Luckiest", PLAY's Fill ShineMask band, coin / gem points from the new rows, "+250" and the leader bubble in Luckiest Guy |
| `…LobbyScreen.HudCorner` | 96640 | 3107356766 | was 95626 / 2084974259: Luckiest Guy advances; the status line and the top bar's tips measure with the label's own font |
| `MatchmakingController.Banner.MatchingBar` | 56296 | 251145602 | was 55458 / 3993987339: gui `TextFont = "Luckiest"` → Luckiest Guy advances, fit and Figma's sizes 60 / 30 / 40 |
| `Client.UI.SoonBubble` | 13118 | 2106738846 | edited in Studio: a layer whose gui says `TextFont = "Luckiest"` gets Luckiest Guy bubbles |

Unchanged: LobbyController, HudMissions, MatchmakingController, every server service. Local copies: `code/` (new)
and `before/` (as they were).

## Template (`tools/build_newlobby.lua`, 16124 / 2913368224)

- **`Screen.Quests`:** the Quest Progress panel in design px (origin 14, 382; panel 372 × 342).
  - 3 rows: the card picture, the shape and body masks, quest text, a cyan bar, "done/goal".
  - The gift icon sits on the first row.
  - The Missions Panel (`Screen.Missions`) is gone from this template. It lives on in the parked lobby.
- **`Screen.SpawnBtn`:** the green PLAY.
  - The rim picture {804, 833, 313.5, 95}, pivot (960.75, 928).
  - `Body.Fill` is the plate picture {815.7, 842.6, 290.5, 75.5} + `ShineMask`.
  - `Title` is Luckiest Guy 45 white + UIStroke "Outline" #058A62 4.5 (BaseThickness 4.5).
- **`Screen.Currency`:** {28, 856, 278.5, 143.5}.
  - Rows: `Coins` {41, 856, 265.5, 60} and `Gems` {28, 926, 278.5, 73.5}.
  - Each row has a Pill, an Icon, a Counter (Luckiest Guy, left) and an AddBtn (gold / blue plus art + ShineMask).
- **Every text is Luckiest Guy.**
  - The hotbar labels' heights are ×19 / 21.48. The players list and the top bar labels are ×1 / 1.155.
  - The CloseBtn padding is refitted. The status heights are 16 / 21 / 21 / 19 over 26.
- **gui attributes:**
  - `SpawnSize` 1.25, `SpawnDesign` "PlayGreen", `LabelFont` "Luckiest", `TextFont` "Luckiest".
  - `QuestsSize` 1.25, `QuestsPhoneSize` 1.45, `NewLobby`, `Built`.
  - `MissionsSize` / `MissionsPhoneSize` removed.
- **Pictures:** 13 uploaded + 1 reused splat (`art/uploads.json`).

## Specs (ServerStorage.Tests.Lobby)

| Spec | Bytes | Checksum | Change |
|---|---|---|---|
| `LobbyHudQuests.spec` | 26247 | 1549378785 | NEW. 21 cases (11-19: +2 for TASKS D28; was 22846 / 3363957413): the pick rule + property loop, counts / bar / fit, the template, Q1 / Q4–Q7, click / hover, pad, every screen, rollback, green PLAY (press opens Gamemodes, nothing deployed), counters + an all-Luckiest Guy scan, Destroy |
| `LobbyHudPolished.spec` | 70620 | 3942278620 | was 70436 / 1212131092: its template falls back to `Drafts.LobbyScreen_PolishedMissions`, so the parked lobby stays tested |
| `MatchingBar.spec` | 38126 | 2121564248 | was 37495 / 1791125860 (`tools/spec_fix2.py`): expects the font the gui's TextFont names, and checks the text sizes in both looks (Luckiest Guy 60 / 30 / 40, FredokaOne ×1.155) |

Results:
- **Before the swap** (specs bound to the draft): LobbyHudQuests 19 / 0, LobbyHudPolished 31 / 0, LobbyHudMissions
  17 / 0, LobbyHudCorner 34 / 0.
- **After the swap:** Lobby 1267 passed / 2 failed / 10 skipped. Both failures were `MatchingBar.spec` still expecting
  FredokaOne. They were fixed by `tools/spec_fix2.py` (above), after which MatchingBar was 30 / 0 and LobbyHud 135 / 0.
  - LobbyHudQuests alone was 19 / 0, with no error or warning logged during the run.
  - The console's "HudPolished:1744: attempt to call a nil value" was the new spec's own bind, which had no
    `SpawnAction` / `Deploy`. Fixed in the same pass.
  - UIKit 145 / 0 (1 skipped), Matchmaking 59 / 0, Settings 350 / 0.
- **Full suite:** 9,320 passed, 1 failed, 104 skipped (252 s).
  - The one failure: Audit/Hud/LeaveTiming "a server "InCombat" … queues ONE retry for the round's lock end"
    (expected 2 requests, saw 1).
  - It waits on the real server clock, and it passed 3 / 3 when run alone (7 / 0 each). It tests the death screen,
    which this build does not touch: a timing flake under the full suite's load.

## Verified

- **Live bind** (playtest 2026-11-19 00:35Z, PC, the Studio test profile):
  - `PlayerGui.LobbyScreen` has `Screen.Quests`, no `Screen.Missions`, and `TextFont = "Luckiest"`.
  - LobbyController DevBridge `State`: `Lobby.Panel = "Quests"`, and the hosted panel's `Design` is `"QuestProgress"`.
  - PLAY is `Ready`, enabled, titled "PLAY", with the rim untinted. `SpawnPivot` is (960.75, 928).
  - Sizes: Spawn / Hotbar / Party 1.25, Currency 0.8. Coins read "162,489" and gems "5,170".
  - The corner is live: the status line, top bar and players list.
- **Logs:** Client and Server are clean. The only line is Studio's own "Assistant plugin version changed" notice.
- **On screen** (playtest 2026-11-19 00:48–00:56Z, PC 1464 × 640 at ~60 fps, Studio in front; captures in
  `captures/`):
  - **The lobby at rest** (`01`): the 3 real quests with the pink glow and the gift, the green PLAY, the counters, and
    Luckiest Guy everywhere.
    - "WIN A CAPTURE THE FLAG ROUND" 0/1 (shrunk to 16 px to fit), "PLAY 2 ROUNDS" 0/2 and "Win 3 Team Deathmatch
      rounds" 0/3 (15 px).
    - Side by side with your Figma frame (`check_figma_vs_game.jpg`), every part matches at the plan's live
      sizes: rows and PLAY ×1.25, the counters ×0.8, the party squares kept, and the live corner (gear + status
      line).
  - **Hover a row** (`02`, `check_rows_rest_vs_hover`): the row lifts and grows ×1.03 with one shine pass, keeping its
    colours and glow.
  - **Click a row** (`03`, `04`): the press pop (×1.04), the row's splat, the menu wipe, then the Missions page on
    CHALLENGES in 0.03 s.
    - BACK returned to the lobby in 0.37 s with the quick pop (`05`, `06`).
  - **PLAY** (`07`, `08`): hover ×1.06 (232 → 246 px wide), lifted, the green kept. A press pops and opens SELECT A
    MODE in 0.04 s.
  - **Matching Bar** (`09`, `check_matching_bar_zoom`): "1v1", "MATCHING..", "0:01" and the ✖'s X, all in Luckiest
    Guy at 35 / 17 / 23 px on this screen.
  - **After a match** (`10`, `11`): the lobby came back with its 3 quests, the coins counted up (+80) and the panel
    sat at rest.
    - The Settings screen opened in the match stayed over the lobby until its BACK. That is a Settings / match
      hand-off, not part of this build. (This was the old FinalSettings. The 5-tab Settings that replaced it later on
      11-19 hides the lobby HUD while it is up; its owed on-screen check includes LOBBY from a bot duel.)
  - **The players list:** a thin vertical line showed under it for one frame during the quick pop (`05`) and was gone
    at rest. It belongs to HudCorner's list, which is unchanged apart from its font.
- **Logs:** Client and Server have no errors from the lobby code.
  - Two picture warnings came during the loading screen's preload: "No asset content representation found while
    do_not_fallback_to_baseline is set to true" for the new + art (coins 137859808319213, gems 123779178111537).
  - Both + buttons draw correctly, and the loading count says "53 pictures, 0 failed". Most likely Roblox hasn't
    finished processing those two uploads. Re-check in a later playtest; re-upload them only if the warning stays.
  - `rbxassetid://203785492` ("Asset type does not match") is not in any screen and has nothing to do with this build.
- **The Studio test profile** (live players untouched): the search formed a bot match at 12.8 s, and my ✖ click
  arrived after "Match found!" (Play-mode captures and clicks each lag a few seconds), so a 1v1 duel ran.
  - The bot won it 0–3 while I was idle; the profile got +80 coins, and its quests were saved unchanged.

## TASKS D28: a quest row opens TASKS on that quest (2026-11-19)

You (the box "Should a lobby quest row open TASKS on the quest you clicked?"): "Yes, do it here". TASKS' plan D28 ★
(approved there with "Go with all the recommendations and make it live") asked for it; the TASKS build added
`PassController:OpenTask(kind, slot)` and left the lobby side to this build. Generator `tools/d28_rows.py` -> splice
`tools/d28_rows.lua` (before / after checksums, single-match edits, compile check); `before/HudQuests_r2.lua` and
`before/LobbyHudQuests.spec_r2.lua` are the files as they were.

- **HudQuests** (39657 / 4164688465 -> 42934 / 3174393258):
  - every quest carries its TASKS task by TasksLayout.rows' own rule: dailies and the two specials by the view row's
    `Slot` (else its place), weeklies by their place in `Slots` (`Daily.3`, `Special.1` = COMPLETE 3 DAILY CHALLENGES,
    `Special.2` = COMPLETE ALL 3 WEEKLY QUESTS, `Weekly.2`);
  - a row click calls `PassController:OpenTask(kind, slot)` in a running game. Its `LobbyController:OpenScreen("Pass")`
    is the route `actions.Open("Pass")` took, so the press pop, the splat and the SPAWN wipe are unchanged; TASKS
    selects the quest and scrolls it into view when it shows (`_focusAsk`);
  - a lobby hook `actions.OpenTask` wins (the specs use it); in Edit, with no hook, or on an error the click opens the
    page at the top as before (`actions.Open("Pass")`; one warning on an error);
  - Inspect: `Rows[i].Task`, `LastTask`, `Stats.Tasks`.
- **LobbyHudQuests.spec** (22846 / 3363957413 -> 26247 / 1549378785, 21 cases): the task mapping, cross-checked against
  `TasksLayout.rows` on the same data (so the two rules can't drift apart); a row click -> OpenTask with the row's task
  and no second open, then without the hook -> `Open("Pass")`.
- **Tests** (13:32Z, the display on): Lobby/LobbyHudQuests 21 / 0, Lobby 1293 / 0 / 10 skipped (TasksScreen and the
  drip / shine specs included), Audit/Lobby 93 / 0.
- **Playtest** (13:33-13:35Z, PC, the Studio test profile; ~10 fps, the Mac short of memory). The rows: `Daily.1` "GET
  REVENGE 3 TIMES" 1/3, `Daily.2` "WIN A ROUND" 0/1, `Weekly.3` "Splat 50 enemies with the Ink Sniper" 3/50.
  - A real click on row 2 -> TASKS open on "Win a round", selected and scrolled to it (494 of 3683), the task card
    "DAILY / Win a round" (`captures/12_d28_daily_row_opens_tasks.jpg`).
  - Closed (PassController DevBridge Back, 0.43 s), then a real click on row 3 -> TASKS on "Splat 50 enemies with the
    Ink Sniper", WEEKLY, SKIP TASK shown (`captures/13_d28_weekly_row_opens_tasks.jpg`).
  - Logs: nothing from HudQuests, PassController or TASKS; only the known asset warnings. Nothing spent.
- **On the way:** my one `script_grep` (13:09Z, mapping the route) froze Studio's MCP link for every session until you
  restarted Studio (the shared CONTRACT forbids it; now in memory and the go-live skill). A lock race with the Settings
  lead (13:25:45 vs :47Z): I gave Studio back and a background loop took both locks once free (13:30:47Z).
- **Rollback:** TASKS' own rollback needs nothing here (the Missions page has no Focus: OpenTask just opens it). To undo
  D28 alone, put `before/HudQuests_r2.lua` back (a code revert).

## Rollback

`rollback_newlobby.lua` (2489 / 3813206500; set `DRY = false` to apply) does two things, with no code change:
- **The lobby:** it moves the new lobby to `Drafts.LobbyScreen_NewLobby` and puts the white PLAY + Missions Panel lobby
  back. HudPolished then binds HudMissions, the old white PLAY and FredokaOne.
- **The Matching Bar:** it gets its FredokaOne and the old X back from the `*Before` attributes, and loses `TextFont`.

`swap_newlobby.lua` (3731 / 3757352775) redoes it.

## Not done / open

- **Seen only on PC.** The phone layout (QuestsPhoneSize 1.45, 44 pt rows) and the console D-pad path are
  spec-checked only.
- **The + art's preload warning:** re-check it in a later playtest (above).
- **TASKS and Settings: held here as you asked (11-18), then built later in their own sessions (2026-11-19).**
  - TASKS: `PassScreen` Version Tasks, after "Go with all the recommendations and make it live" in that session
    (record `reference/tasks_plan/build/CHANGES.md`).
  - Settings: `SettingsScreen` Design Tabs, after "Build it" in that session (record
    `reference/settings_newinkshot/build/lead/CHANGES.md`).
  - Neither edited this build's modules or specs: their records list no HudQuests / HudPolished / HudCorner /
    MatchingBar / SoonBubble / lobby spec push, so the checksums above stand. (Checked from the records at 12:40Z
    on 11-19; Studio was not re-read while the Settings build's full suite held it.)
  - What changed for the lobby: PASS opens TASKS at the top, and so did a quest row until TASKS D28 (built the same day,
    section above); TASKS' playtest opened it from PASS (12:15-12:31Z). Settings hides the lobby HUD while it is up and
    brings it back on close (`SettingsTabs._lobbyHud`; its on-screen check is owed in that session).
  - ~~Open, lobby side: TASKS D28~~ - built 2026-11-19 (section "TASKS D28" above): a quest row opens TASKS with
    that quest selected.
- **Not published:** WIP only.
- **SoonBubble** was edited in Studio only. If a sync ever drops the edit, re-add the 5 lines:
  - `FONT_LUCKIEST = Font.fromEnum(Enum.Font.LuckiestGuy)`;
  - `luckiest(layer)`, true when the layer's `TextFont` is "Luckiest";
  - `textWidth(text, lg)`;
  - the label's `FontFace` picks Luckiest Guy for such a layer;
  - the pill's width is measured with the same font.
- **Q-D9:** the Missions Panel's saved ◀ / ▶ setting stays in the profile, unused.
- **Inspect's `Play.Fill`** reads the plate picture's unused background colour (163, 162, 165). It is harmless
  (the rim and the plate are pictures), but don't read it as a tint.
