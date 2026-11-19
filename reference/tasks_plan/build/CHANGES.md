# TASKS — build record, 2026-11-19

The user (2026-11-18, after seeing the plan page): *"Go with all the recommendations and make it live"*.

Plan: `reference/tasks_plan/PLAN.md` (round 3, every ★ D1–D28). Figma: Splatoon UI › NewInkShot 2214:918 › GROUP
"Teleporting" **2226:2698** (the user's 11-18 Luckiest Guy frame). Art: the frame's own 2× renders + white masks
(`art/`, `art/assets.json`, 28 uploads). Studio only; **not published** (the user's call).

## What is live in WIP (not published)

- `StarterGui.UI.PassScreen` **is the TASKS frame** (gui attributes `Version = "Tasks"`, `Figma = "2226:2698 …"`,
  `Swapped = "2026-11-19"`). Same ScreenGui name and the same root frame name `Missions`, so Keys.UiScreens, ScreenPolicy
  (Menu, DisplayOrder 39, Pop, OpenWipe), LobbyController.soonRoute (PASS), MissionsController's banner rule and the 27-screen
  counts are unchanged. PASS on the lobby bar (and the Missions panel's VIEW ALL) opens it behind the SPAWN wipe.
- The 11-04 Missions page is **parked** as `StarterGui.UI.Drafts.PassScreen_Missions` (the rollback; the Missions specs'
  MissionsFake picks that name first, so they keep testing it). `Minimal` (the coming-soon frame, SHOP topic) is copied
  unchanged into the new screen.
- `PassController` binds the new child module **`PassController.Tasks`** when the gui's Version is "Tasks", else
  `PassController.Missions` as before (one branch in `bindMissions`). It also hands TASKS the weekly quests, SKIP TASK (a Quest
  Reroll through `InventoryController:RequestUse("QuestReroll", slot)`), its answer (InventoryController `LastUse`) and the
  rerolls owned; `PassController:OpenTask(kind, slot)` opens TASKS on one task (D28).
- `MissionsView` rows carry the daily's plain `Text` (its own case; `Title` stays upper case for the Missions page).

## How it behaves (PLAN §4–§6, every ★)

| Part | What the player gets |
|---|---|
| The screen | the lobby blurred (`Lighting.TasksBlur` 0 → 12, live only) under the frame's 22 % scrim; the frame's square overlay (Party Invite's tiled checker, re-centred on this frame's overlay) |
| TASKS list | WEEKLY: the week's timer "5 DAYS 8 HOURS" + all **3** weekly quests (D3); DAILY: header + Refresh, a timer above each of the 6 dailies; SPECIAL: Daily3 / Weekly3; PASS: "TIER n/19" + the 19 season tiers as cards with a ring (D12) |
| Cards | the frame's card (frame, white body, stopwatch, task in its own case, count, slanted bar), tiles in the frame's colours with the game's pictures: coins (orange), gems (pink), items (purple, ConsumableConfig icons), PASS XP (the frame's cyan + XP book), crates (CrateConfig icons), titles ("TITLE") |
| Select (D8) | click / tap / A: the yellow outline (the frame's own picture) + a 2 % pop + the CardShine band; hover / pad focus = the white outline + 1.5 % |
| Task card (D5) | banner WEEKLY / DAILY / SPECIAL / PASS + its timer (H:MM:SS to the week's / the day's reset; tiers "TIER n/19"), the task as its title, what it pays ("+250 coins · +10 gems · +50 PASS XP"), count + bar |
| CLAIM (D7) | hidden until a daily / special / tier is done, then pops up over the bar (and on the task card); sends `RequestClaimMission`; on the answer the rewards rise from their tiles as words with their pictures, CLAIMED ✓ pops in, the card greys |
| Weekly done | paid at once (QuestService): COMPLETE ✓, the card greys, what it paid rises |
| Refresh (D10) | today's RESET: SURE? (orange, 2 s), the second press redraws the unfinished dailies (they fold and unfold 40 ms apart); hidden once used until 00:00 UTC |
| SKIP TASK (D9) | on an unfinished weekly while a Quest Reroll is owned: SURE? (2 s), then one reroll on THAT quest; the card folds into its new quest; hidden with none left; no ×N badge |
| Timers | count once a second; a day timer turns orange as it reads 0:59:59 (E7) |
| Sections (M14) | Q / E, LB / RB jump WEEKLY → DAILY → SPECIAL → PASS (header 36 px under the top edge, a 6 % pop) |
| Scroll (M10) | wheel steps (0.30 s Cubic Out), touch drag with a settle, pad focus keeps the card in view; 28 px edge fades + a 6 px bar while it moves |
| Open (M1) | at the wipe's reveal + 0.05 s: blur + overlay, the TASKS panel from the left, rows 40 ms apart, bars fill, the task card from the right, SKIP / CLAIM and the X pop (≈ 0.6 s) |
| Close (M12) | X / B / Backspace: both columns slide out, the X shrinks, the blur lifts, then Back (no wipe) |
| Devices (§6) | PC / ultrawide: the board (ultrawide centred, the overlay fills the sides); console: ×0.92 + glyphs (B on the X, X on Refresh, Y on SKIP TASK, LB / RB on the banner), counts ×1.15; tablet: counts ×1.2, 44 pt touch areas; phone: list ×0.6 left (full height), task card ×0.8 right, the X ×0.62 top-right, counts ×1.35 (ink top kept), touch areas |
| No ink | no splats on this screen (D13); calm at rest (only the countdowns change) |

## Code (checksum = (h·31 + byte) mod 2³², read back from Studio)

| Module | Path | Bytes | Checksum | |
|---|---|---|---|---|
| Tasks (binder) | `Client.Controllers.PassController.Tasks` | 104,857 → 113,280 | 4011636844 → 466533980 | new; then the long-name fix (below) |
| TasksLayout | `PassController.Tasks.TasksLayout` | 20,325 | 271592111 | new |
| TasksMotion | `PassController.Tasks.TasksMotion` | 5,440 | 1792005693 | new |
| PassController | `Client.Controllers.PassController` | 51,311 → 53,937 | 1136556118 → 4280113909 | + the Tasks branch, actions, OpenTask, Inspect Design |
| MissionsView | `ReplicatedStorage.Shared.Missions.MissionsView` | 8,567 → 8,804 | 452033345 → 2442031122 | + `Text` on daily rows |

Sources: `code/`; before: `before/`. Pushed as staged chunks (Studio's HTTP to this Mac is refused: Assistant allowlist),
each checked by bytes + checksum + compile before anything changed (`tools/stage_push.py`, `push1.json`, `push2.json`);
PassController and the binder's later fix by exact-string `multi_edit`, checked after.

## Template

`code/template_tasks.lua` (+ the Look-frame / TasksStroke patch, the same tree as the builder's current version) built
`Drafts.PassScreen_Tasks`, now live: Missions > Scrim, Board (Offset 1920 × 1080 + `Fit`) > Overlay (`Cover`) > Squares; List >
Panel, Clip > Content, EdgeTop / EdgeBottom, ScrollBar, Banner; Detail > Panel, Divider, Body, ActionBtn > Look, Banner; Close >
CloseBtn > Look; FlyLayer; Templates > Card, Timer, Header, Divider, Fly. Every GuiObject of the frame anchored at 0.5, 0.5
(asserted, 0 off). Outlines carry `TasksStroke` (not `BaseThickness`: UiScale.Attach would scale them by the screen, not by
their group); the binder writes their thickness from each group's drawn scale (UIScale leaves UIStroke alone).

## Specs

| Spec | Bytes / checksum | |
|---|---|---|
| `Tests.Lobby.TasksScreen.spec` | 16,775 / 595964696 → 17,892 / 2495743554 | new (19 cases) + the long-name case (20) |
| `Tests.Missions.MissionsRules.spec` | 23,053 / 499996089 → 23,140 / 1235240251 | the view's CONTRACT §3 shape + `Text` |

## Checks

- **Smoke test** (Edit, FreshRequire, a clone in ServerStorage): open → 30 rows in 4 sections, the first weekly selected →
  select a daily → CLAIM (sent once, 3 reward words) → Refresh (SURE?, then Reset) → section jumps → SKIP TASK (SURE?, then
  Skip 2) → phone → close (Back once) → Destroy leaves 0 runtime parts.
- **Picture check while the Mac was locked** (Studio draws nothing): the bound preview's visible parts printed into Studio's
  log and repainted with the uploaded pictures (`tools/redraw.py` → `captures/redraw_*.png`: rest, daily, pass, phone,
  console). Board / panels / X land on the frame's boxes at the window's scale (absolute positions within 1 px). Found and
  fixed: grown counts on phones crowded the task line (they now keep their ink top).
- **Specs** (Edit, filtered, after the swap): Lobby/TasksScreen 19/0, Missions 143/0, PassScreen 24/0, Audit/Lobby 93/0,
  UIKit/Contracts 12/0, UIKit/UiScreens 16/0, UIKit/OpenWipe 10/0. UIKit as a whole: 142/3 — UiFx ×2 and UiFxOoze, the known
  real-time drip specs that fail whenever Studio isn't drawing (no UiFx code changed). Lobby (everything): 1,287 / 3 / 10
  skipped — the 3 are Lobby/LobbyDrips (×1) and Lobby/LobbySpawnShine (×2), the lobby's real-time drip / shine sweeps, the
  same not-drawing kind; none touches PassScreen. The full suite was not run (Studio at 15 GB with swap near full, and not
  drawing): run it after the on-screen check.
- **On-screen check (Edit, 2026-11-19 12:15–12:28 UTC, the Mac unlocked):** `tools/preview_tasks.lua` binds a clone of the
  live template (StarterGui.TasksPreview, non-Archivable) with fresh code and the spec's sample; `tools/preview_close.lua`
  removes it. Captured: rest, a done daily (CLAIM on the card + the task card), CLAIM → rewards rising → CLAIMED + grey,
  Refresh and SKIP TASK both on SURE?, PASS ("TIER 18/19", rings, CLAIMED ticks), console (×0.92, LB / RB, X, Y, B glyphs),
  phone (list ×0.6, task card ×0.8, X ×0.62; the ×1.35 counts sit ~5 px from the task line and from the bar). The board
  overlaid on the Figma frame (`captures/compare_rest_figma_studio.jpg`): banner, panel, first timer, first card, X and task
  card land on the frame's boxes. Found, no fix needed: the card's CLAIM drew blank in Edit for its first frames (its two
  white-mask pictures load the first time the hidden button shows); the live game preloads every picture of the bound
  screens, templates included (UiPreload), and the playtest showed no blank button.
- **Live playtest (2026-11-19 12:24–12:31 UTC, Studio test profile; display woken with `caffeinate -d -u`):** PassController
  `Design = Tasks`, history `bound:PassScreen (minimal + missions)`, 30 rows of the profile's real quests. The real PASS
  button (LobbyScreen Hotbar) → the SPAWN wipe → gui on at 1.23 s → the list slides in, `Lighting.TasksBlur` 0 → 12 in
  0.38 s → open (phase flag at +1.0 s). A real click on weekly 2 → yellow outline + its task card ("Win 3 Team Deathmatch
  rounds", "+500 coins · +2× Coin Boost", SKIP TASK). E → DAILY, Q → WEEKLY. Refresh: SURE?, then the reset: 6 new dailies
  from the server 0.12 s after the second click, Refresh hidden 0.33 s later (`[MissionsService] … RESET redrew daily slots
  1–6`). SKIP TASK: SURE?, then a Quest Reroll (3 → 2, `[ConsumableService] … used QuestReroll on quest 2`), the card and the
  task card became "Get 15 head-hit splats" 0/15, SKIP TASK stayed (2 left). The X → closing, blur 12 → 0 in 0.24 s, Back
  once, lobby back, PassScreen off at 1.29 s (history `shown | back | hidden`). Logs: no TASKS / Pass / Missions warning
  on Client or Server (one unrelated asset warning, `rbxassetid://203785492`, on both). Nothing was claimable in the profile,
  so CLAIM stayed hidden live (claim was checked in Edit and in the spec). **The Studio test profile spent:** today's daily
  reset and 1 Quest Reroll (3 → 2). Captures: `captures/live_*.jpg`, `captures/studio_*.jpg`,
  `captures/tasks_live_check_sheet.jpg` (sent to the user).
- **Display-dependent specs re-run with the display on (12:30 UTC):** Lobby/TasksScreen 19/0, UIKit 145/0 (1 skipped),
  Lobby/LobbyDrips 2/0, Lobby/LobbySpawnShine 4/0: the 6 earlier failures were only Studio not drawing.

## Rollback

`rollback.lua` (Edit): the Missions page back as UI.PassScreen, TASKS back to Drafts.PassScreen_Tasks. No code change needed
(PassController binds Missions for any Version but "Tasks"). The 11-04 `missions/build/lead/rollback.lua` refuses after this
swap (it expects Version "Missions"): run this one first.

## Long quest names (2026-11-19 12:50–13:27 UTC, the user: "Yes, fix them")

Asked after the live check showed "Splat 50 enemies with the Ink Sniper" shrunk to ~60 % on its card. Measured: of the 98
names QuestCatalog can draw (every template × tier × gun), 68 shrank on the card's one line (median 65 %, worst 51 %:
"Get 12 head-hit splats with the Ink Burst Rifle"), and the task card's title shrank for 81 (worst 39 %).

- **Cards:** a name that fits at 31 px stays as the frame drew it; one that needs ≤ 13 % shrink stays one line (27–30 px);
  longer ones take **two lines at 26 px** (all 98 fit), split where the longer line is shortest ("Splat 10 enemies / in one
  round", never a lone last word), their ink centred between the body's top and the bar. The count then moves **beside the
  bar** (right-aligned at the name's right edge, ink centred on the bar); the bar ends 14 px before it and is never longer
  than the frame's bar (shortest seen: 221 of 312 px). CLAIM sits 3.5 px lower on a two-line card so it doesn't cut the
  second line (it then reaches the body's bottom edge). Phones / consoles: the same, with their count bumps.
- **Task card title:** one line at 58 px (down to 49), else **two lines at ≤ 46 px** (the longest: 41 px) within 495 px,
  ink centred between the banner's visible bottom and the divider, and centred on the panel (like the divider, bar and
  button; the frame's one-line title sits 20 px left of that, kept for one line).
- **Code:** `PassController.Tasks` 104,857 / 4011636844 → **113,280 / 466533980** (helpers `textBounds`, `balance`,
  `lineFit`; `_taskLayout`, `_countLayout`, `_titleLayout`; `_writeTexts`, `_fillDetail`, `_layout`, `_renderCard`
  use them; Inspect rows gain `Lines`, `TaskSize`, `CountSize`, `BarFull`, the detail `TitleLines`, `TitleSize`;
  Inspect texts drop the line break). `Tests.Lobby.TasksScreen.spec` 16,775 / 595964696 → **17,892 / 2495743554** (+1
  case: the longest name on two lines, its count beside a shorter bar, the title on two lines and back to one).
  Files: `longnames/` (before / after / diff, `binder_edits.json`), `tools/preview_tasks_long.lua`. Pushed by exact-string
  `multi_edit`, each step checked by checksum + compile.
- **Checks:** Lobby/TasksScreen 20/0 and Lobby/PassScreen 22/0 on the final code; Edit captures with the longest names on
  PC and phone (`captures/long_final_pc.jpg`, `long_v3_daily.jpg`, `long_final_phone.jpg`, sheet
  `captures/tasks_long_names_sheet.jpg`, sent). Not played live (Studio was short on memory); the Edit preview runs the same
  binder on the live template.
- **On the way:** at 13:09 UTC Studio's built-in Assistant MCP transport hung (log: `LuaHangedScript …
  ModelContextProtocol.WebSocketTransport` line 204) after its local helper restarted; every MCP call timed out until the user
  restarted Studio (13:20). The edit in flight then (the title's 495 px room) had not landed; re-applied and checked.
- **Rollback of this fix only:** put `longnames/Tasks.before.lua` back (or reverse `longnames/binder_edits.json` + the later
  hunks in `longnames/Tasks.diff`); the spec case can stay (it would then fail, by design).

## Not done / owed

- ~~On-screen check + live playtest~~ — done 2026-11-19 12:15–12:31 UTC (Checks above).
- ~~The full suite~~ — run by the Settings (NewInkShot) build under its lock (12:34–12:39 UTC, screen locked): TESTS FAILED
  9,445 passed, 6 failed, 104 skipped (268 s), confirmed in Studio's log. No failure in Lobby/TasksScreen, Missions or
  Lobby/PassScreen. The 6 = UIKit/UiFx ×2, UIKit/UiFxOoze, Lobby/LobbyDrips, Lobby/LobbySpawnShine ×2: the draw-dependent
  specs, which all passed at 12:30 with the display on (above).
- ~~Long quest names shrink to fit~~ — fixed 2026-11-19 (two lines; section above).
- ~~D28's lobby side~~ - built 2026-11-19 by the lobby build (`reference/lobby_hud_polished/build/newlobby/CHANGES.md`,
  "TASKS D28"): a quest row calls `PassController:OpenTask(kind, slot)`; playtested on a daily and a weekly.
- Publish (the user's call).
