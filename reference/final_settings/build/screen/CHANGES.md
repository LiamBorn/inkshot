# FinalSettings build: screen session (fs-screen)

2026-11-02. The user's request: "Now implement the SettingsPlan into Studio under the WIP place": the Figma frames
scaled for Mobile, Console and PC, the plan's animations, tweens and effects, no Account page. This session's part
(CONTRACT.md §4.1, §4.2): `Menus.Model.FinalLayout`, `Menus.Screens.SettingsFinal` and its spec.

`Menus` = `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus`.

## Pushed (all new scripts; nothing existing was edited)

| Studio path | Before | After (checksum, bytes) | Local copy |
|---|---|---|---|
| `Menus.Model.FinalLayout` (ModuleScript) | did not exist | **1453924470**, 17743 | `FinalLayout.lua` |
| `Menus.Screens.SettingsFinal` (ModuleScript) | did not exist | **1016641697**, 111870 | `SettingsFinal.lua` |
| `Menus.Screens.SettingsFinal.StandIn` (child ModuleScript) | did not exist | **3961568857**, 29656 | `StandIn.lua` |
| `ServerStorage.Tests.Menus.SettingsFinal.spec` (ModuleScript) | did not exist | **2871055150**, 20032 | `SettingsFinal.spec.lua` |

Checksum = `(h * 31 + byte) mod 2^32` over the source. Every push went through the recipe (local file → port 8952 →
GetAsync → checksum → `ScriptEditorService:UpdateSourceAsync`), each after checking Studio still held the previous
push. Intermediate SettingsFinal pushes: 2832057671 → 2593354377 → 1713859991 → 1814781687 → 1570456134 → 410627863 →
3499766180 → 2011443311 → 2534986789 (the selected-tab splat lands through SettingsInk) → 1016641697 (final: the
touch header fix, see the last section). The spec was created with multi_edit as `SettingsFinalSpec`, renamed, then pushed.

Pulled for reference (unchanged, checksums verified): `live/` holds SettingsInkShot 1462347791, Settings (facade)
255443371, SettingsBinding 3570412299, InkShotLayout 2830638159, SettingsLayout 965069538 (systems later pushed
3459608322), Kit, UiScreens (+ Transitions, ScreenPolicy, OpenWipe, ScreenCloner), InkSplat, Fade, UiFx, UiScale,
InputConfig, KeyBinds, KeyBindsController, SettingsConfig, SettingsController, TestKit, TestRunner, FreshRequire, and
the other sessions' FinalRows 1171874914 / SettingsInk 3862361268 as they were when I bound against them.

## Spec

`RunDetailed({ Filter = "Menus/SettingsFinal" })`: **TESTS PASSED: 28 passed, 0 failed, 0 skipped** (on the imported
`Drafts.SettingsScreen_Final`, with the real FinalRows and SettingsInk). It covers:
- FinalLayout: four pages, no Account; Language / Announcer hidden; the ★ row order of every page; Aim Assist in Aim
  Mode's slot on a pad and on touch; 18 binds with their pad buttons, none on touch; game units (60, 82, 1.00, 80);
  pickers → steppers on touch; Invert runs the track backwards.
- SettingsFinal: binds the template and refuses a broken one; every page's rows from FinalLayout; device re-flow;
  ◀ ▶ adjust; M1 stagger and nothing stepping once open; M2 rail restack + the selected-tab splat (+8 / +66, −9°,
  147 px) on the new tab; Q / E wrap; M13 fold + dry + every value written back with the screen off; M15 scroll + soft
  edges; SAVE toast + ink + no edit (auto-save, D16); RESET SURE? → defaults; SURE? disarms after 3 s; pad glyphs, ring on
  row 1, Y saves, X resets; TV board ×0.92; phone (72 px rows, steppers, no binds); tablet (76 px rows); anchors 0.5;
  no dead buttons.

## Edit-mode previews (`captures/`)

`sheet_pages.jpg` = every page on PC / phone / TV. Single frames: `pc_1..4` (+ `pc_3b_graphics_scrolled`,
`pc_4b_controls_binds`), `phone_1..4` (844 × 390 pt touch layout), `tv_1..4` (+ `tv_4b_controls_binds`: the pad
buttons). Made on the imported template in a non-Archivable `StarterGui.FinalSettingsPreview` folder with a frozen
clock (`FinalBridge` "Freeze" / "At" / "Step"). `tv_2` / `tv_3` still show three ink droplets frozen in place by a
stepping bug fixed right after (the ink is now stepped while SettingsInk reports busy); `tv_4` is after the fix.

## How the screen works (for the lead and the go-live)

- Built by the facade like SettingsInkShot: `SettingsFinal.new(app, parent, gui, screens)`. The facade still needs its
  `Design == "Final"` route (lead).
- Rows: `FinalRows.build(kind, prototype:Clone(), item, app.Settings, ctx)` for every row of the four pages at bind
  (and again when the device / layout class changes). ctx = the contract's fields plus `Width`, `RowHeight`,
  `BaseRowHeight`, `Layout` ("Board" | "Phone" | "Tablet"), `HideDesc` (canvas < 1000 px), `TenFoot`, `Clock` / `Now`
  (the screen's clock, frozen in previews), `Wake` (FinalRows then lets the screen step the row until its Step returns
  false), `KeyBindsController`. Fields that don't exist in SettingsLayout are skipped (none today).
- Motion: every number is `SettingsMotion.T`; the screen draws everything from one clock in `_render(t)` (curves via
  `SettingsMotion.at` / `ease` = TweenService:GetValue), with a Heartbeat only while something moves (open, switch,
  close, scroll, hover / press, toast, ring glide, woken rows, live ink / droplets).
- Fades: a tracking fader per group (background, fades, panel + splats + divider, header, each tab, each row, BACK,
  footer, toast) against live values; the screen's own state writes (tab art cross-fade, SAVE glow, SURE?) go into
  the fader's base directly. Everything is hidden before `UiScreens:Show`; the close hides the screen with
  `Transition = "None"` before the values are written back (the Transitions gotcha).
- M1 starts at UiScreens' `OnReveal`; `OnPresent` (under the wipe) puts the background up at once. The panel flash
  (`ink:OpenFlash(panel, 0)`) at +0.06 s; the selected-tab splat lands at `T.SelectedSplat.OpenDelay` (0.12 s).
- The selected-tab splat (CONTRACT §0): the screen places it at its rest size (147 px, Rotation −9, centre +8 / +66 of
  the tab, riding the restack) and, the moment it reaches a tab, calls `ink:Land(SelectedSplat, nil, { Self = true,
  Preset = "Stamp", Drops = T.SelectedSplat.Drops })`: SettingsInk lands the part itself (UIScale "InkLand" + a turn,
  put back at rest) and throws the preview's droplets; `ink:Close()` dries them. (The first version posed it with
  InkSplat.land and threw its own InkSplat.Spray; replaced at fs-ink's and the lead's request: those droplets were ~2x
  the preview's and Close couldn't reach them.) Verified in Edit: InkLand 1.48 at +0.15 s of the open, 1.28 at +0.10 s
  of a switch, gone with Rotation −9 at rest.
- M2: tabs resize 117.73 → 144.07 and the rail restacks (gap 21.69, the preview's); each tab's art / glow / label /
  arrow is re-placed every frame from boxes measured from the import (Inactive drawn for 117.73, the rest for 144.07);
  the old page leaves in 0.09 s while the new one comes in 35 ms apart; the splat jumps and lands after
  `T.SelectedSplat.Delay` (0.04 s).
- M13: rows on screen fold bottom-first 22 ms apart, then the board fades and shrinks to ×0.85 (InkFx) or ×0.985;
  `ink:Close()` at the start, `ink:Clear()` when the hide ends. The ink layer is inside the board in every layout
  (touch included), so it goes down with the screen.
- M15: a ScrollingFrame "Scroller" in the List: eased CanvasPosition on mouse / pad, native momentum on touch; soft
  edges are gradient overlays in the panel's own colour (no CanvasGroup), the import's ScrollBar is the thin bar.
- Footer: SAVE = press + glow pulse + `ink:Press(save, green, 8)` + the toast "SETTINGS SAVED" in the footer's middle
  (the screen moves it; `ink:Toast(toast, 1.6, { Move = false })` lays the ink); RESET = SURE? (red art, red ink) then
  `view:ResetToDefault(0.04 × i)` for the page's rows, disarms after 3 s; BACK = red ink + `app.Back()`.
- Pad (D14): glyphs LB / RB / B / X / Y; the white + green ring (M14) glides 0.15 s; ▲▼ chain, ▼ from the last row to
  RESET / SAVE; ◀▶ → `view:Adjust`; LB / RB pages with the ring on row 1; X / Y bound with CAS at 3101 only while the
  screen is up; TV (IsTenFootInterface) = board ×0.92.
- Touch (D13): phone (< 500 GUI px tall) canvas = 1.3 × pt, tablet canvas height 800; rail 208 / 290, rows 72 / 76,
  steppers, no binds, no subtitle / version on a phone; the panel art, corner splats, header, footer and BACK are
  re-placed with the preview's touchGeom.
- Switches read (nil = on): `SettingsMotion.InkFx`, `SettingsMotion.CornerSplats`, and the gui attribute `InkFx = false`.
- DevBridge `FinalBridge` (BindableFunction in the screen clone): Inspect, Rows, Tab, Press (Save / Reset / Back /
  PadX / PadY / TabN), Device, TenFoot, Viewport (Vector2), Freeze (true / false / time), At (s after the open), Step
  (dt), Scroll (y, eased?), Focus (row index or a button name), Hover, Show, Hide, InkCalls, InkRecorder.

## Choices to know about

- Aim Assist also shows on touch, in Aim Mode's slot (PLAN D12 "Aim Assist (pad / touch)"; the game already offers it
  there). The preview only swapped it in on console.
- The rail keeps the preview's even 21.69 px gap; Figma's tops differ by up to ~1 px.
- The selected-tab splat is cut at the board's left edge (a `SplatClip` frame, like Figma's Board Clip): on 21:9 and TV
  it doesn't poke into the background.
- Hover lightens the grey-tinted Inactive tab art and RESET's art through ImageColor3 (the preview's brightness 1.3 / 1.1).
- The version line is `V<PlaceVersion> (BETA) • <COUNTRY>` (full name for common countries, else the code).

## Owed / not done here

- The facade route (`Design == "Final"` → SettingsFinal), the swap / rollback, the full suite and the playtests (lead).
- Not seen live: the SPAWN wipe → OnReveal hand-off, real mouse hover / wheel, real touch momentum, a real pad (the
  previews drive the bridge on a frozen clock).
- The Edit preview folder `StarterGui.FinalSettingsPreview` (non-Archivable) has been deleted; the spec was re-run on
  the final push (2534986789) against the LIVE template (the lead swapped `StarterGui.UI.SettingsScreen` to the Final
  design and routed the facade meanwhile), with SettingsMotion 4280265712, SettingsInk 1359466778 and FinalRows
  745245080: 28 / 28 passed.
- Studio's MCP link dropped twice on `screen_capture` near the end (it came back each time); a mid-open motion frame
  was skipped for that reason. The 12 page captures above are complete.

## Live fix: touch header text (2026-11-02, after the lead's playtest)

The lead's live playtest found two bugs in the touch layout that the Edit previews couldn't show:
1. On touch (tablet and phone), Header.Title / Subtitle and Footer.Version drew ~10x too tall (live captures in
   `../coordinator/captures/live_13_*`, `live_14_*`).
2. Back on the board layout after touch, the title sat in its imported 800 px box, shifted right (`live_15_*`).

Cause: UiScreens runs `UiScale.Attach` on the screen before any binder. Its watch calls `UiScale.FitLine` on every
FitLine TextLabel whenever the label's parent changes AbsoluteSize (and on every Show via `Refresh`), and FitLine puts
`label.Size` back to the label's `BaseSize` attribute (the imported size), switching to TextSize 100 + a "BigText"
UIScale when that box measures > 100 px. On touch the screen grows the Header / Footer frames to the whole canvas, so
the imported title size measured 349 px → BigText 3.49. Back on the board, FitLine restored the 800 px imported width
under the centre of the screen's wider (left-aligned) title box. Removing the `FitLine` attribute at bind didn't help:
the watch already existed. Edit previews have no UiScale attached, so they looked right.

Fix (`SettingsFinal.lua`, `putText`): every text label the screen sizes itself (title, subtitle and their switch
copies, the version line, the tab labels) gets the written box as its `BaseSize` and is re-fitted at once with
`UiScale.FitLine`, the game's existing pattern (QuestPanel, DashView). UiScale's later re-fits then keep the screen's
box, and its > 100 px BigText still works on 4K screens. The `FitLine` attributes stay on the labels.

Live-like Edit check: `repro_fitline.lua` (a rendered clone with `UiScale.Attach`, board → tablet → phone → board,
UiScale's deferred re-fit last).

Pushed 2026-11-03 03:19 UTC under `build/.push_lock`: SettingsFinal 2534986789 → **1016641697**.
Repro (`repro_fitline.lua`, Edit, rendered clone + UiScale.Attach, 1464 × 640 viewport; title / version / General tab label):

| State | Before (2534986789) | After (1016641697) |
|---|---|---|
| board | title 785×33 at x 481 | title 785×33 at x 481 |
| touch (tablet) | title 884×349, TextSize 100, BigText 3.49; version 568×198, BigText 1.99 | title 1129×36, no BigText; version 480×14 |
| touch (phone) | title 509×212, BigText 2.13; version 328×121, BigText 1.21 | title 548×26, no BigText; version hidden (276×8) |
| board again | title 474×33 at x 637 (imported box, shifted) | title 785×33 at x 481 |
| tab switch, then idle | — | AUDIO label left at 27.45 tab px, GENERAL centred (the screen's boxes kept) |

The "before" numbers match the lead's live readings (884×349, BigText 3.49; the 474 px box). Spec Menus/SettingsFinal on
1016641697: 28 passed, 0 failed.
