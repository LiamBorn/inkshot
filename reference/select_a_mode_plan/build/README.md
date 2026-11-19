# Select A Mode build (2026-11-17)

**The ask** (the user, 2026-11-17): "Import this plan into Studio make sure to directly import the Figma Frame from
"InkShotNew" page into WIP 1. Make sure to remove the current Select a Mode frame and replace it with the new one".
The plan: `reference/select_a_mode_plan/PLAN.md` (all D1–D20 ★ chosen 11-17; page https://claude.ai/artifact/SahxQXv2yQqQbxA8P7LndL).

**Result (WIP place, not published):** `StarterGui.UI.GamemodesScreen` is now the Figma SELECT A MODE frame (Splatoon UI ›
NewInkShot `2214:918` › GROUP "Teleporting" `2242:3129`), gui Version / Design **"SelectAMode"**, bound by the new
`GamemodesController.SelectAMode`. The previous picker (the 11-13 GamemodeSelector) is out of the live UI, parked as
`StarterGui.UI.Drafts.GamemodesScreen_Selector` (the rollback; its four specs keep running on it there).

## What was built

| Piece | Where | Record |
|---|---|---|
| Template (the Figma frame, part by part) | `StarterGui.UI.GamemodesScreen` (built as `Drafts.GamemodesScreen_SelectAMode`, swapped in) | `import/code/build_selectamode.lua` (14092 / 599355646 = the built tree), `import/code/prep_pictures.py`, `import/uploads.json` |
| Binder (fork of GamemodesSelector, same API) | `Controllers.GamemodesController.SelectAMode` (83650 / 3712720608) | `binder/code/SelectAMode.lua` = `GamemodesSelector.base.lua` (79045 / 1049392008) + `binder/code/SelectAMode.patch` (42 steps, `apply_patch.py`) |
| Motion data (PLAN §5 on GamemodesMotion's engine) | `GamemodesController.SelectModeMotion` (3166 / 1309134438) | `lead/code/SelectModeMotion.lua` |
| Device maths (PLAN §6) | `GamemodesController.SelectModeLayout` (5681 / 3081648008) | `lead/code/SelectModeLayout.lua` |
| Dispatcher line (Version "SelectAMode" → SelectAMode) | `GamemodesController` 47807 / 3192859517 → 48344 / 1081498451 | `lead/hunks.patch`, `lead/before/`, `lead/after/` |
| Spec | `ServerStorage.Tests.Lobby["SelectAMode.spec"]` (23867 / 3141406593, 16 tests) | `specs/code/SelectAMode.spec.lua` |
| Spec fix (the 11-13 swap problem again) | `Tests.Lobby["GamemodesMinimal.spec"]` line 80: 37803 / 1398326783 → 38003 / 190996296 (skips a live gui with Version "SelectAMode" too) | this file |
| Swap / rollback | `lead/swap.lua` (run 2026-11-17), `lead/rollback.lua` | — |

Checksums: `CHECKSUMS.tsv` (`h = (h * 31 + byte) % 2^32` over every byte).

## The template tree (board px = the Figma frame's; every GuiObject AnchorPoint 0.5, 0.5)

```
GamemodesScreen (ScreenGui; IgnoreGuiInset, DeviceSafeInsets, Sibling; attrs Version/Design "SelectAMode", Backdrop "Squares",
│                CloseX "All", ClickSplat false, OpenShine, FlyIn, SearchChip, Matchmaking, ShowsSearch, UiScaleSelf, LiveSince)
├ Backdrop (2 x 2 of the screen, transparent: the lobby shows through, blurred by Lighting "GamemodesBlur" Size 12)
│   └ Squares (1920 x 1080, UIScale = the board fit) └ Grid (ImageLabel: the ui-resources grid tile 900 px, Tile 399.648 px,
│        4400 x 4400 at (966.5, 526.1), Rotation 11 = the Figma rect's lattice phase) └ Fade (UIGradient 96.81°: your white
│        fade, 0 at the top-right → 32 % at the bottom-left; its Offset sweeps in from (-0.032, 0.270) on open, E3)
└ Screen (the safe area)
    ├ Board (1920 x 1080, UIScale Fit) └ Content (the title, cards and X: board x 346.08..1580.16, y 138..808.32, UIScale Scale)
    │   ├ Header { Underline (your white 30 % wedge), Title { Shadow, Text } "SELECT A MODE" Luckiest Guy 68, hard shadow 3/4 px 85 % }
    │   ├ Cards { CaptureTheFlagCard, TeamDeathmatchCard, FreeForAllCard } (ImageButton 393.6 x 536.16; ModeId, QueueId, Order)
    │   │     ├ Body (CanvasGroup, the regular card: fades as one under Selected)
    │   │     │   ├ Art (the inner plate 378.36 x 520.92, clips) { Picture (the map capture, UIScale for the 1.08 → 1 settle),
    │   │     │   │       Shade (#151515 + your 8-stop UIGradient), Checker, CheckerFlip (your ui-resources checker 13 %), Shine }
    │   │     │   └ Plate (your navy plate with its two cut corners)
    │   │     ├ SearchGlow (the lime ring + glow picture, hidden)
    │   │     ├ Selected (your tilted plate + 7.26 px white outline with the card's art, ImageTransparency 1, UIScale 0.85)
    │   │     └ Text { Title { Shadow, Text } (two lines, Luckiest Guy 56, line 61 px), SearchChip { Shadow, Pill, Label, Clock },
    │   │              FoundChip { Shadow, Pill, Label } } (lime #B2F02C pills, 2.5 px black stroke, hard 4 px shadow)
    │   └ CloseX (ImageButton: your red X, 99.84 x 91 at its Figma spot)
    └ Party (your column, own UIScale; placed by SelectModeLayout) { InviteBtn { Selected, Panel, Plus } (85), Me { Selected,
          Panel, Headshot } (125) } + PartyRow's PartyMember2..4 (restyled to the 85 px square and stacked above you by the binder)
```

**Pictures** (all the frame's own art: black + white sheet exports from Figma at 2×, matted to real alpha by
`prep_pictures.py`; Figma's plain node exports come back flattened on the #1E1E1E canvas): `import/uploads.json`
— sel_ctf / sel_tdm / sel_ffa (Selected looks), plate, glow, art_ctf / art_tdm / art_ffa (the Key Art captures cropped like
Figma's FILL), checker_left / checker_right (the raw ui-resources texture at 13 %, the left one with its 8 % black shade, the
right one turned 180° as in Figma), close, panel_big, panel_small, plus, underline, grid (the raw 900 px grid texture), and the
11-13 sel_square (reused for the squares' Selected look).

## Checks
- Studio vs Figma (`import/checks/studio_board_1.jpg` blended over `work/figma_board_clip.png`): cards, labels, title,
  underline, X and the square overlay's lattice line up (the squares coincide, no doubling).
- Smoke test (Edit preview, binder on the template): open (overlay 0 → 1, pictures 1.08 → 1, X 0.6 → 1), hover FFA (Selected
  1, Body 0, ×1.04), hover X (×1.08), press TDM → Queue QuickTeamDeathmatch, SEARCHING 0:05 + ring, a party of 3 stacked
  above you with your crown.
- Specs after the swap (filtered, Edit): SelectAMode 16/16, GamemodeSelector (4 specs, on the parked copy) 188/188,
  GamemodesMinimal 24/24, GamemodesScreen 25/25, LobbyFlow 20/20, UiScreens 16/16, OpenWipe 10/10, UIKit Contracts 12/12,
  Core Contracts 10/10, TeleportScreen 9/9, PartyClientR2 16/16.

## Rollback
Run `lead/rollback.lua` in Edit: the GamemodeSelector goes back to `UI.GamemodesScreen`, this screen back to
`Drafts.GamemodesScreen_SelectAMode`. The dispatcher line stays (it binds only Version "SelectAMode").

## Live playtest (2026-11-17, Studio Play, PC 1464 × 640 viewport)
- `GamemodesController.DevBridge:Invoke("Open")`: the screen opens over the blurred lobby (GamemodesBlur), your square
  overlay, the title, the X, the three cards and your column with your headshot (`import/checks/live_open.jpg`).
- Pad focus (`GuiService.SelectedObject` = FreeForAllCard): your tilted Selected plate pops, ×1.04 (`live_focus_ffa.jpg`).
- `Press TeamDeathmatchCard`: Queue QuickTeamDeathmatch → SEARCHING + the lime ring (`live_search_tdm.jpg`) → a match formed
  in 0.3 s → the screen closed into the match (Tidewater Plaza · Team Deathmatch loading, round countdown 10 s).
- Not covered live (specs cover them): the X / Backspace / B close, "+" → Party → Back, a 2-account party, phone / tablet /
  TV emulation, a real gamepad. Studio drew at ~9 fps in the background (RenderStepped 9/s), so short motions were not
  filmed; the MCP plugin dropped on real mouse input and some screen captures (retry after ~30 s).
- Console: `rbxassetid://89085145978844` (the X picture) logged "No asset content representation … do_not_fallback" during
  the loading preload, like several older ids; it rendered fine in every capture.
- A `UIKit` spec run that was not this build's (an Assistant command during the playtest) reported 3 timing failures in
  UiFx / UiFxOoze while Studio was throttled; this build's filtered runs above were all green.

## 2026-11-17, later: the old picker deleted (your words: "Delete the old picker")
`StarterGui.UI.Drafts.GamemodesScreen_Selector` (the 11-13 GamemodeSelector template, 281 parts) is deleted. Studio did
not record an undo point for it (ChangeHistoryService refused the recording), so `lead/rollback.lua` no longer works.
Kept on purpose: the `GamemodesController.GamemodesSelector` module and its `SelectorKit` / `SelectorFly` (the new
`SelectAMode` binder requires them), `GamemodesMotion` / `GamemodesLayout` (the new modules build on them) and the four
GamemodeSelector specs (the two that need the template now skip cleanly; they come back if it is rebuilt).
To get the old picker back: restore a place version from before the deletion (Studio File > Version History), or rebuild
it with `reference/gamemode_selector/build/import/code/build_selector.lua` (+ `fix_runtime_scale.lua`, then the 11-13 23:10Z
/ 23:14Z fixes in its CHANGES.md) into `Drafts.GamemodesScreen_Selector` and run `lead/rollback.lua`.
Specs after the deletion (Studio log, 2026-11-18 00:01Z): Lobby/GamemodeSelector 148 passed, 0 failed, 3 skipped (the
template tests skip now; 188 ran while the template was parked), Lobby/SelectAMode 16/16, GamemodesMinimal 24/24,
GamemodesScreen 25/25, UiScreens 16/16.

## Phone and console check (2026-11-18, your words: "Test it on phone and console too")
Emulated in Studio, not on hardware: the live template bound by SelectAMode in an Edit preview, drawn at each device's size
(gui `PreviewSize` + `SetDevice`), measured part by part (`checks/device_check.lua`). Screenshots: `import/checks/
device_sheet.jpg` (TV with pad focus on Team Deathmatch; iPhone 14 safe area with a party of 3 and a search running).

| Device (pt) | Card | X | "+" | You | Names / pills / title | Result |
|---|---|---|---|---|---|---|
| iPhone SE 667 × 375 | 179 × 244 | 54 | 44 | 65 | 25.5 / 14.0 / 31.0 | OK (after the fix) |
| iPhone 14 safe area 750 × 369 | 205 × 280 | 54 | 44 | 65 | 29.3 / 14.1 / 35.6 | OK (after the fix) |
| Android 20:9 800 × 360 | 204 × 278 | 54 | 44 | 65 | 29.1 / 14.0 / 35.3 | OK (after the fix) |
| iPad 1024 × 768 | 279 × 381 | 65 | 57 | 83 | 39.8 / 19.2 / 48.3 | OK (after the fix) |
| iPad Air 1180 × 820 | 325 × 443 | 75 | 65 | 96 | 46.3 / 22.3 / 56.2 | OK |
| TV 16:9 (90 % title-safe) | 235 × 320 | 54 | 45 | 67 | 33.5 / 16.1 / 40.6 | OK |
| PC 16:9 | 233 × 318 | 54 | 50 | 74 | 33.2 / 16.0 / 40.3 | OK |

Every size: all parts on screen (TV: inside the title-safe area), your column clear of the title, X and cards, also with a
party of 4. **Found and fixed:** phones drew "+" at 40–42 pt and the iPhone SE's X at 42 pt and pills at 12.4 pt (the
plan's rule: 44 pt targets, X 54 pt, text >= 14 pt), and on the iPad a party of 4 reached the Capture the Flag card.
SelectModeLayout now keeps your column's scale >= 44 / 85 on phones, puts the tablet content right of your column, and
returns CloseXScale (touch X >= 54 pt) and PillScale (pill text >= 14 pt), which SelectAMode applies (patch steps 43–46).
**TV gamepad:** the default focus is Team Deathmatch; < > move between the cards, ^ from any card goes to your X (v back to
the card you left), < from Capture the Flag goes to your column, > from the column back to the first card; focus wears the
Selected plate / grows the X 8 % / turns "+" a quarter; A on a card queues it, B closes. (In Edit your own square has no
PartyHit, so the column was "+" only; live, PartyRow's PartyHit puts you under "+".) SelectAMode.spec 16/16 with the new
phone / iPad rules. Not tried: a physical phone or console, Studio's Device Emulator, real touch / controller input.

## Device Emulator (2026-11-18): skipped at your request ("Skip the emulator")
Studio's emulator can't be switched from the Assistant (`StudioDeviceEmulatorService` returns nil to its scripts), so it
needed your click; you chose to skip it. Ready if wanted later: `checks/emulator_check.lua` (run on the Client datamodel of a
playtest started with the emulator on a phone or console: real device detection, the real safe area, pad focus).

## Restore point (2026-11-18 00:36Z, your words: "Save a restore point")
Saved WIP to Roblox as **place version 1798** (Team Create), titled "Restore point before publish (2026-11-18): Select A
Mode live picker + unpublished WIP features" (Studio shortened the title to fit). Nothing was published. To go back to it:
Studio File > Version History (or the Creator Dashboard's place versions) > version 1798 > Restore.
