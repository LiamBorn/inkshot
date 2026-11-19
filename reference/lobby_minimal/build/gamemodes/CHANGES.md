# Lobby Minimal — Gamemodes (lm-gamemodes) build record

2026-10-30 (UTC 00:57–01:55). User, 2026-10-29: "After the plan is completely finished please look everything over and
implement all of the UI, make sure everything is scaled for Mobile, Console, and PC." → every ★ pick G1–G18 of
`../../screens/gamemodes/NOTES.md`, under `../BUILD_CONTRACT.md`. Studio: WIP (studio_id 57931115-4569-4563-9aa3-70f0214a567e).
Edit only; no playtest (the lead's); nothing live until the lead's swap.

## What exists now

- **Template** `StarterGui.UI.Drafts.LobbyMinimal.GamemodesScreen` (Folder) › **`Minimal`** — built by `template_minimal.lua`
  (2,679 / 798465892) through `GamemodesMinimal.build` (MinimalKit), Desktop layout, `Visible = false`, attributes
  `Version = "Minimal"`, `Screen = "GamemodesScreen"`. 193 GuiObjects (Frame 82, TextLabel 71, ImageLabel 26, TextButton 14;
  UICorner 50, UIStroke 29, UIScale 12, UIListLayout 11), **every anchor 0.5, 0.5 (asserted)**.
  ```
  Minimal › Scrim (2 x 2, not Active) + Canvas (Fit UIScale) › Shell {Top {Back, Title "Gamemodes", Currency}, Divider,
    Content {List {Sec_Arcade/Duels/Ranked {Label, Sub}, Tabs {Tab_1-3, Bar} (phones), Rows {Row_<Card> x 8: Icon, Title,
             Rule, Status {Dot, Check, Clock}, Chip | Level, Ring, Pose}},
             Panel (fill), Body {Section, Title, Rule, Facts {F1-F4 {Line, Key, Value}, End}, Steps {Label, S1-S3}, Lock},
             Act {Note {Dot, Icon, Text}, Play, Block {Spinner, Text, Cancel}, Found {Check, Text, Map}}},
    Foot (key hints), Toast}
  ```
  Rows carry today's `Card` names and `QueueId`s (Ranked "") so the controller's queue path is unchanged.
- **Code** (all `Client.Controllers.GamemodesController` unless said):
  - `GamemodesMinimal` (NEW binder + builder + layout): `build(parent)`, `layout(refs, "Desktop" | "Phone")`, `refs(root)`,
    `bind(gui, actions)` → `SetMatchmaking / SetProfile / SetPreferred / Prepare / PlayEntrance / Reset / Step / Key /
    GetDefault / Press / Select / SetMode / Refit / Inspect / Destroy`, `StayOpen = true`; today's `SetSearching /
    SetRotation / SetVersion / SetHeadshot` kept as no-ops.
  - `GamemodesModel` + a dated **Minimal** section (pure): `Minimal` (sections, modes, texts, holds), `minimalMode`,
    `minimalOrder`, `queueOf`, `cardForQueue`, `minimalFacts(card, fill)`, `minimalDefault`, `sectionStep`, `rowStep`,
    `levelLine`, `actionState(card, state, serverNow, flags)`. Nothing above the section changed.
  - `GamemodesController`: dispatcher + StayOpen + Cancel + FoundHold + refusals + default pick + keys + profile (below).
  - `Client.Controllers.MatchmakingController`: **HideUnder** only (G6).

## Decisions → built

| # | Pick (★) | Built |
|---|---|---|
| G1 | one list + one detail panel, one Play | `List.Rows` (8 rows, 76 px) + `Panel/Body/Act` (1000 × 832) |
| G2 | ARCADE / DUELS / RANKED headers | section labels + subs ("Drop in · bots fill the empty seats", "Rounds · one life each · vs bots for now", "Season 1") — no COMPETITIVE |
| G3 | Arcade first | rows CTF, TDM, FFA, 1v1–4v4, Ranked |
| G4 | stay open after Play (reverses the 10-20 quick Back) | controller skips `QueueBackDelay` when `binder.StayOpen`; gui attribute **`BackAfterQueue = true`** = the 10-20 quick Back |
| G5 | Match found 1.2 s, then close | `FoundHold = 1.2`: Found / Teleporting while shown → `:Back()` (once per found match) |
| G6 | banner hidden under Gamemodes | MatchmakingController `HideUnder = "GamemodesScreen"` (gui attribute overrides, `""` = today's dock) **and** the screen's gui attribute `ShowsSearch` (set by GamemodesMinimal while bound) → the banner stays down / steps aside, lands 0.17 s after the screen hides |
| G7 | default = searched, else last queued this session, else TDM | `GamemodesModel.minimalDefault`; controller `SetPreferred(lastQueued)` before `Prepare`; `LobbyController.Defaults` pick = the selected row |
| G8 | "Play" / "Switch to 2v2" | `actionState` Primary |
| G9 / G10 | no party row, no version line | not built (the old binder keeps them for the rollback) |
| G11 | Ranked: lock + "Reach level 100 to unlock Ranked." + level + bar | `Body.Lock`, level from `LobbyController:GetData().Level` |
| G12 | "When you press Play" 3 steps | `Body.Steps` (desktop) |
| G13 | facts in the model, checked vs QueueConfig | `minimalFacts` (+ CompetitiveFill "HumansOnly" wording); spec checks TeamSize / MaxHumans / JoinInProgress / BotFill / MapPool / FFA 8 + party 1 |
| G14 | no live counts | none |
| G15 | phone: tabs + ≤ 4 rows + 3 facts | `layout(refs, "Phone")` (1097 × 507), Kit.fit's onMode |
| G16 | gamepad: focus = selection, A = Play, X = Cancel, LB / RB sections | rows `NextSelection` graph (left/right = self, phone: within the section), `SelectionGained` → select, Activated on a pad = Play; controller CAS keys |
| G17 | double-click a row = Play | two activations ≤ 0.35 s (binder clock) |
| G18 | the frame inside the same ScreenGui, `LobbyStyle` dispatcher | `Minimal` beside `Screen`; dispatcher in `binderModule(gui)` |

Plus (from the device check, beyond the NOTES' phone sketch): phones draw the small texts (chips, section label, fact keys, the
note, the row clock, the lock line) at **17 px** and taps at **≥ 56 px** (tabs 56, action slot 60, Cancel 56) so the
narrowest phone (667 × 375, Fit 0.61) keeps ≥ 10 pt text and ≥ 34 pt taps; the quiet hint note is hidden on phones (a
refusal / switch / off line still shows). X / C cancel a running search from any row (also in the Switch state).

## Controller (GamemodesController) changes

- **Dispatcher** `binderModule(gui)`: `GamemodesMinimal` when `gui.Minimal` exists, no gui `Style = "Current"`, and
  `env.Minimal()` (= `MinimalStyle.isMinimal()`); else `GamemodesScreen` (today's, unchanged). A minimal module that fails
  to load falls back to today's.
- **Feed** `feedMinimal(state)` (on `StateChanged` and the 4 Hz tick): `SetMatchmaking(GetState(), serverNow, { Off, Refused })`.
  Off = no MatchmakingController or gui `Matchmaking = false`. Refused = a `Join` that returned false ("Couldn't start the
  search") or a search that ended (`Cancelled` / `Idle`) with a non-silent reason (`MatchmakingModel.reasonText`), for
  `RefusedHold` 2.2 s.
- **Cancel**: `ACTIONS.Cancel` / `:Cancel()` → `MatchmakingController:Leave()`. `ACTIONS.Queue` now returns the result.
- **Keys** (ContextActionService, High priority, only while shown, sunk only when the binder used them): Enter / KeypadEnter =
  Play, C / ButtonX = Cancel search, Q / ButtonL1 and E / ButtonR1 = section, Up / Down = rows. B / Backspace stay
  InputRouting's Back.
- **Profile**: `SetProfile(Coins, Gems, Level)` from `LobbyController:GetData()` at bind / shown / each version tick.
- Env gains `Profile`, `ReasonText`, `Minimal`; Inspect gains `Design, StayOpen, FoundBackPending, Refused, LastQueued, KeysBound`.

## Code (bytes / checksum `(h*31 + byte) mod 2^32`; `before/` = the pulled live copies, `code/` = what is in Studio now)

| Script | Before | After |
|---|---|---|
| `…GamemodesController` | 34,009 / 2471126069 | **45,678 / 3510693897** |
| `…GamemodesController.GamemodesModel` | 11,142 / 472494936 | **25,344 / 3302550330** |
| `…GamemodesController.GamemodesMinimal` | — (NEW) | 43,437 / 3530626935 → 44,085 / 2731309572 (Refit, phone labels) → 44,784 / 286842578 (phone taps + text) → 44,885 / 2538743069 (phone lock line) → **45,071 / 1334047277** (cancel from any row) |
| `Client.Controllers.MatchmakingController` | 34,415 / 68737407 | **36,657 / 3193184217** |
| `ServerStorage.Tests.Lobby["GamemodesScreen.spec"]` | 28,195 / 390827914 | **28,603 / 2484470508** (clones drop `Minimal`: today's binder stays tested) |
| `ServerStorage.Tests.Lobby["GamemodesMinimal.spec"]` | — (NEW) | 31,954 / 2605576308 → **32,156 / 209382046** |

Unchanged, read (pulled): `GamemodesScreen` 23,643 / 285405956, `MatchmakingController.Banner` 35,015 / 3977997372,
`MatchmakingModel` 27,661 / 3233170495, `Lobby/Matchmaking.spec` 40,367 / 864514248. Kit read from Studio: MinimalKit
51,133 / 4225262318, MinimalStyle 6,002 / 1501666347 (the lead's v4). Pushes: `push.json` (6 scripts, dry run first),
`push2`–`push5.json` (binder / spec follow-ups), every line "match, compiles".

## Specs (filtered, Edit)

| Filter | Result |
|---|---|
| `Lobby/GamemodesMinimal` (NEW) | **23 passed, 0 failed, 0 skipped** |
| `Lobby/GamemodesScreen` (today's binder) | **25 / 0 / 0** |
| `Lobby/Matchmaking` | 32 / 0 / 0 |
| `Lobby/LobbyFlow` | 19 / 0 / 0 |

GamemodesMinimal.spec: the frame (parts, marks, QueueIds, no COMPETITIVE, anchors 0.5, no full-screen Active frame, text ≥ 13,
phone layout: 60 px rows, tabs, 3 facts, taps ≥ 44 design px); the model (action area in every state, default, steps, level
line, facts vs QueueConfig); controller + binder (dispatcher incl. `Style = "Current"` / `Minimal() = false`, panel per mode,
Play stays open with the search block + row clock, Switch + X from any row, Cancel + toast, Found → Back at +1.2 s,
refusals, Ranked / Matchmaking = false / no controller never join, default row + registered pick, keys, double-click, phone
mode, `BackAfterQueue`, K1 entrance + rest, a clean Stop); MatchmakingController HideUnder (steps aside / lands again; a
search started under the screen lands when it hides; `HideUnder = ""` keeps the dock).

## Device check (Studio not drawing: `screen_capture` timed out → layout dumps)

`tools/dump_layout.lua` (the lead's, copied) on a non-Archivable clone of the live gui + the draft `Minimal` in StarterGui,
bound by the real binder (`Refit` + Step per size) → `dumps/*.json` → `../tools/render_dump.py` → `captures/device/*.html`
(+ `.jpg` via `kit/record.mjs … page`). Sizes: 1920×1080, 2560×1440, 3840×2160, 1366×768, 1280×720, 1024×768, 1180×820
(desktop) and 932×430, 844×390, 800×360, 667×375 (phone layout).
- **rest** and **searching** at all 11 sizes, **switch / found / ranked / refused** at 1920 / 844 / 667, **gamepad focus** at
  1920, **phone searching** at 844 / 667: **0 issues** (nothing off the root, no tap < 32 pt on phones, no text < 10 pt).
- Found and fixed on the way: the first dump ran a size behind (no `Refit`; added); 13–15 px labels at 9.1 pt and 29 pt
  tabs on 667 × 375 (→ 17 px, 56 px); the X hint / cancel missing in the Switch state (→ any row).
- Known (kit): the 16:9 board letterboxes on 4:3 / 16:10 / narrow phones (scrim covers all).

Captures: `captures/gm_rest_1920x1080.jpg`, `gm_search_1920x1080.jpg`, `gm_switch_1920x1080.jpg`, `gm_found_1920x1080.jpg`,
`gm_ranked_1920x1080.jpg`, `gm_refused_1920x1080.jpg`, `gm_pad_1920x1080.jpg` (gamepad focus), `gm_phone_search_844x390.jpg`,
`gm_rest_844x390.jpg`, `gm_ranked_844x390.jpg`, `gm_rest_667x375.jpg`, `gm_search_667x375.jpg`, `gm_ranked_667x375.jpg`;
every dump's page in `captures/device/`. The preview clone was destroyed afterwards.

## For the lead (the swap)

1. Move `StarterGui.UI.Drafts.LobbyMinimal.GamemodesScreen.Minimal` into **`StarterGui.UI.GamemodesScreen`** (beside `Screen`;
   keep the gui's `Version = "InkShotGamemodes"` — today's spec finds the live gui by it). No Keys / ScreenPolicy /
   registration change (same ScreenGui). Your `UiScreens.showsMinimal(gui)` then drops the open wipe / transition for it.
2. Nothing to set on `MatchmakingScreen` (HideUnder defaults to "GamemodesScreen" in code).
3. Rollback: `MinimalStyle.LobbyStyle = "Current"` (all), or GamemodesScreen `Style = "Current"` (this screen);
   `BackAfterQueue = true` (only the 10-20 quick Back); MatchmakingScreen `HideUnder = ""` (only the dock).
4. Playtest checks owed (live only): hotbar / SPAWN → K1 open; Play TDM → the screen stays, the banner stays down; Back →
   the banner lands ~0.17 s later with the same clock; reopen → banner steps aside, row + block show the clock; Switch;
   Found → the screen closes at +1.2 s, TELEPORTING / wipe / teleport as before, the return lands on the lobby; keys
   Enter / C / Q / E; a pad (default row, D-pad, A, X, LB / RB, B); phone layout.

## Not done / open

- No playtest (the lead's) and no live capture (Studio wasn't drawing: the visual check is the dump redraw).
- K2 (close) belongs to UiScreens' hide path (the binder plays K1 at the reveal; at hide it rests).
- Real input not seen live: CAS keys, the pad selection graph, double-click timing (specs drive `Key` / `Press`).
- The Ranked level comes from `LobbyController:GetData().Level` (the lobby's profile data); seen only with spec fakes.
- `GamemodesController.GamemodesScreen`'s party row / version line stay in today's design only (G9 / G10).

## 2026-10-30 — lead edit after the live playtest (this session was idle)

User: "Yes, fix them". The footer's Enter / A hint now follows the button: "Switch" while it reads "Switch to …", none
when Enter does nothing (your own search's block, match found, Locked / Off / Busy); before it always said "Play".
`RefreshHints` in GamemodesMinimal (it already re-runs on every action change).

| Script | Bytes | Checksum | Was |
|---|---|---|---|
| `GamemodesController.GamemodesMinimal` | 45457 | 1181266009 | 45071 / 1334047277 |
| `Tests.Lobby.GamemodesMinimal.spec` (3 HintLabels checks in existing cases) | 32481 | 3009963573 | 32156 / 209382046 |

Pushed by `push6.json` (checksum-verified, compiles). Runs: GamemodesMinimal 23/0, GamemodesScreen 25/0, Matchmaking 41/0.
The arcade "Map: Tidewater" line was checked and is right (quick-play maps skip test maps), so it was left alone.
