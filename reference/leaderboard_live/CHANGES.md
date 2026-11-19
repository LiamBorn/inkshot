# Leaderboard & Quests: live in the gameplay, held on Tab (WIP place, 2026-10-10)

## The request

> Now make this live in the gameplay
> 1. To open this click "Tab"
> 2. Make sure to make all look at the Leaderboard and fill out all the information going down the list
> 3. As for the quests leave that be, there will be another chat that will take care of that

"This" is the import `StarterGui.UI.Drafts.LeaderboardQuestsScreen` (Figma "Leaderbord&Quests" 668:146,
`reference/leaderboard_quests_export/`). The user's answers:

| Question | Answer |
|---|---|
| Tab held the map | **Map stays on M only.** Tab is the leaderboard; the map keeps M and the pad's View button |
| Open style | **Hold Tab to show**, hide on release |
| Rows | **"Show everyone, with list scrolls but show the 2 different teams"** |
| Devices | **Keyboard only for now** |
| Quests | left as imported; the weekly quests session fills `Screen.Quests` (agreed split, see below) |

## What it does

- **Hold Tab** in a round: the screen fades in (0.18 s) over the HUD; release: it fades out (0.14 s). It shows wherever
  the round HUD may show, **also while splatted**. It doesn't show over the open stage map (M), in menus, in the lobby,
  at the round end, or while a TextBox has focus (chat, the admin bar's own Tab completion).
- **The mouse is freed while it is held** (ScreenPolicy `FreeCursor`), so the list can be scrolled with the wheel or
  its scroll bar. The wheel over the list scrolls it; it doesn't switch guns (the list takes the input).
- **The list** (`Screen.Leaderboard.Panel.List`, a ScrollingFrame):
  - every player of the round, bots too (players who left drop off);
  - one section per team: a **team bar painted in the team's ink** with the team's name and its totals (Score, Kills,
    Deaths, Assists), then its players. **The viewer's team comes first.** A team mode always shows both teams, even
    an empty one. Free-for-all modes are one list without team bars;
  - inside a team: **best first by the round's match score** (`Shared.Modes.MatchScore`, the same score and order the
    MVP and the top-5 line-up use at the end: 100 per kill, 50 per assist, −25 per death, 300 per flag capture, never
    below 0). Score reads "1,203";
  - **the viewer's row**: an inner ring and the name in their ink (toward white). Every row's thin outline takes its
    team's ink;
  - **opening scrolls just far enough to show the viewer**; while held, the player's own scrolling stays;
  - it is rebuilt only when the roster changes (kills, deaths, assists, names, teams, leavers, colours; in Capture the
    Flag also the scores), also while hidden, so it opens complete.
- **Key caps:** the HUD's map card shows **M** (was TAB). The key bar's "Leaderboard TAB" stays on keyboards; on a
  pad the Leaderboard shortcut hides (no pad key yet: View holds the map).
- **Quests panel and the Weapons placeholder:** untouched (the import's sample texts until the quests work fills it).

## Why Tab isn't an InputConfig action

Every InputConfig action must have a gamepad and a touch input (the Glyphs and CrossPlatform/Coverage specs), so a
keyboard-only action can't live there; the admin bar's "\" works the same way. `MatchHud` reads Tab straight from
`UserInputService:IsKeyDown(Tab)` (not while a TextBox has focus). If a `Scoreboard` action is added to InputConfig
later (with pad / touch inputs), MatchHud uses it instead automatically (`KeyHints.isBound("Scoreboard")`).

## Template (`make_live.lua`, then `canvas_fix.lua`)

- **Backup:** `StarterGui.UI.Drafts.LeaderboardQuestsScreen_Import` = the import as it was (Row1..Row8).
- `Screen.Leaderboard.Panel`: Row1..Row8 → one **`List`** (ScrollingFrame, 884 × 606 design px at (450, 387) of the
  900 × 700 panel, under the column header; scroll bar 6 px, white 35 %), with two templates the binder clones:
  - **`Row`** (the old Row1, 849 × 50) + **`Bar.Highlight`** (a 3 px inner ring, hidden; the viewer's row shows it);
  - **`TeamHeader`** (849 × 40): the Row's look, its Bar's gradient white → grey so the team's ink shows; sample "LIME".
  - Gaps as attributes on `List` (design px at 1080p): PadTop 6, PadBottom 8, **RowGap 21** (the design's 71 px
    pitch), HeaderGap 10, SectionGap 26. Edit the templates and these attributes in Studio.
  - The authored `CanvasSize` is the window. **A ScrollingFrame's CanvasSize scale is measured on its parent** (the
    panel), like Size: the first push had (1, 1) = the panel's size, which drew the templates 700/606 too tall in
    Studio and made the canvas 15 % too tall in game; `canvas_fix.lua` set it to the List's own Size and the binder
    writes `List.Size × heights`.
- The screen moved to **`StarterGui.UI.LeaderboardQuestsScreen`** (Enabled = false; UiScreens clones it).
- Header, Quests, Weapons: untouched. Every frame anchored at 0.5, 0.5, sized in scale; no child named "Name".

## Scripts

| Script | Before → after | What |
|---|---|---|
| `MatchHud.Screens.LeaderboardScreen` | new → 3461119706 | the binder (pure `sections(store)` and `layout(sections, metrics)`; `:Step(shown)`, `:Reset()`, `:Inspect()`) |
| `UIController.MatchHud` | 3856905493 → 1061610092 | binds the screen last (guarded like the show's modules); `wanted(..., boardHeld)`; `boardHeld` (Tab via UserInputService, or a future Scoreboard action); steps the board every frame; `:SetPreviewBoard(open)`; Inspect `Leaderboard`; Reset / Destroy |
| `MatchHud.Screens.GameplayScreen` | 451782890 → 139855448 | the Leaderboard shortcut hides where it has no key (pads); comments (the map card's M) |
| `MatchHud.KeyHints` | 2053371123 → 3338618910 | Scoreboard's pad fallback "" (was VIEW, which holds the map) |
| `Shared.Config.InputConfig` | 301252830 → 492530767 | Map = { M } (was { M, Tab }) |
| `Shared.Types.Keys` | 1362358533 → 3233117273 | `UiScreens.LeaderboardQuestsScreen`: 18 registered screens |
| `UiScreens.ScreenPolicy` | 2923002119 → 2976438420 | `LeaderboardQuestsScreen`: Overlay layer, Order 2 (DisplayOrder 24: over the death screen and the stage map, under menus), Fade, FreeCursor, no sound |
| `Tests.Hud.Leaderboard.spec` | new → 2952329455 | 12 cases: sections, layout, the template, the binder, scrolling to the viewer, MatchHud's policy + wiring, input |
| `Tests.UIKit.UiScreens.spec` | 4275527018 → 3676824112 | 17 → 18 screens |
| `Tests.UIKit.Contracts.spec` | 3474258518 → 3592833854 | 17 → 18 |
| `Tests.UIKit.Integration.UiTemplatesLive.spec` | 507610994 → 2823464906 | `>= 18` |
| `Tests.Hud.DeathFlow.spec` | 1631044908 → 3840265661 | the late-bind order ends with the leaderboard |
| `Tests.Hud.HudPolish.spec` | 2647111658 → 3013128086 | the map card shows M |
| `Tests.Hud.HudScreens.spec` | 4181058800 → 2986846167 | no Leaderboard shortcut on a pad |
| `Tests.InputCamera.InputProcessor.spec` | 3328306774 → 2896344006 | the map is held with M in the 3 map cases |
| `Tests.CrossPlatform.TouchParity.spec` | 1023835245 → 4260775493 | the same |

`code/`: `received/` (the pulled sources), `before/` (roll-back copies), the pushed files, `patch_hud.py`,
`patch_specs.py`, `push.lua`, `checksums.json`, `cks.py`.

## Coordination

- **Weekly quests session:** owns `Screen.Quests` (a QuestController fills it via `UiScreens:WaitFor("LeaderboardQuestsScreen")`)
  and one new call-out in `HudCallouts`; it doesn't touch the files above. Told it: the screen's name, gameplay only
  for now (lobby = ask the user), keyboard only.
- **UI ink-splat motion session:** `respawnWipeScreen` and its CoverLead branch in MatchHud kept; GameplayScreen's
  `_stepSplats` and the MotionStyle switch kept.
- **Weapon showroom session:** its Keys / ScreenPolicy entries kept; its keys don't use Tab.

## Verified

- **Tests (Edit):** `Hud/Leaderboard` 12/12. **Full suite: 4155 passed, 1 failed, 90 skipped.** The one failure is
  the TestingMap map validation in `Maps/TidewaterPlaza`, which also failed before this work (map geometry).
- **Layout probe** (`probe_live.lua`, the import kit's probe on the live template): 11 sizes from iPhone SE to 4K,
  no overlaps, nothing off screen, no squeezed text; 0.00 px from the Figma sections at 1080p.
- **Filled list** (`preview_live.lua`, 10 v 10 fake data, the viewer "LiamBorn" 8th on Bravo), measured in Studio:
  - Bravo's bar first, in its ink, "BRAVO 12,775";
  - the viewer's row inside the window after the open scroll (5 px);
  - the columns line up with the header;
  - every name and number fits;
  - the canvas is exactly `Canvas` list heights at 667×375, 844×390, 1280×720 and 3840×2160. Row text is at least
    11 px on a phone.
- **Not done:**
  - **No screenshot:** Studio wasn't drawing (a tween probe didn't move; the window was in the background), so
    `screen_capture` timed out.
  - **No playtest:** for the same reason, RenderStepped wouldn't run MatchHud. The real Tab read and the freed cursor
    are still unseen in play. The spec covers MatchHud's wiring with a preview source.

## Roll back

- **Screen:** move `StarterGui.UI.LeaderboardQuestsScreen` back to `StarterGui.UI.Drafts` (or delete it and rename
  `Drafts.LeaderboardQuestsScreen_Import`).
- **Code:** push `code/before/*.lua` where the live checksum is still the "after" above; delete
  `MatchHud.Screens.LeaderboardScreen` and `Tests.Hud.Leaderboard.spec`. Without the Keys entry MatchHud binds no
  board (it is guarded), so restoring Keys + InputConfig alone also brings Tab back to the map.
