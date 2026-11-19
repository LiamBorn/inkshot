# wf-layout API: `LobbyController.WeaponsFinalLayout` (FinalWeapons device layouts)

2026-11-04, wf-layout. One ModuleScript, `StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.WeaponsFinalLayout`.
Numbers = the preview (`preview/finalweapons.js` BOARD + `touchGeom`), PLAN §6, D14–D16. No requires at load time (UiScale and
GuiService are looked up lazily inside `apply`), so specs can FreshRequire it alone. Status: **pushed 2026-11-04** (45,263 bytes, checksum 1730144646; local copy `build/layout/WeaponsFinalLayout.lua`); details still open with wf-screen are marked ⚑.

## Modes and words

`"Desktop" | "Wide" | "Console" | "Tablet" | "Phone"`.

**Layout px** = the coordinates every box / spot below is in:
- board modes (Desktop, Wide, Console): **board px**, the 1920 × 1080 Figma board (origin = `Base Color`);
- touch modes (Tablet, Phone): **canvas px**, the touch canvas = the safe area divided by `Unit` (pt per px):
  - Phone: `Unit = min(H / 507, W / 901)`, so the canvas is 507 tall (wider on wide phones): 844 × 390 → 1097 × 507 (the plan's
    phone exactly, 1 px = 0.769 pt); iPhone 15 safe area 734 × 372 → 1000 × 507; iPhone SE 667 × 375 → 901 × 507.
  - Tablet: `Unit = min(H / 800, W / 1067)`: 1024 × 768 → 1067 × 800 (the plan's tablet, 1 px = 0.96 pt); 1180 × 820 → 1151 × 800.

## Functions

| Function | Returns |
|---|---|
| `Layout.mode(viewport: Vector2, input: string?)` | `input` is case-insensitive: `"Touch"` → **Phone** when `viewport.Y < 500`, else **Tablet**; `"Gamepad"` / `"TenFoot"` (also `"Console"`, `"Pad"`) → **Console**; anything else (`"KeyboardMouse"`, `"Keyboard"`, `"Mouse"`, nil) → **Wide** when `viewport.X / viewport.Y > 2`, else **Desktop**. `viewport` = the ScreenGui's AbsoluteSize (= `Final.AbsoluteSize`, the safe area; GUI px = pt on phones). |
| `Layout.input()` | runtime helper: `"Touch"`, `"Gamepad"`, `"TenFoot"` or `"KeyboardMouse"` from UserInputService / GuiService (the binder may pass InputController's device instead: same words) |
| `Layout.plan(mode, viewport?, opts?)` | **pure**: the whole layout as data (below). `viewport` default = the mode's design size (1920 × 1080; tablet 1024 × 768; phone 844 × 390) |
| `Layout.apply(final, mode, opts?)` | lays the template out (below) and returns its `plan`. Idempotent; call it on bind, on every `Final.AbsoluteSize` change and on a device change, then read your rest positions for the motion |
| `Layout.grid(mode, viewport?, opts?)` | `{ Spots = { Vector2 } (slot corners, 18 = 6 rows), Card = Vector2 (rest card), Selected = { Offset = Vector2, Size = Vector2 } (from the slot corner), RowStep = number, PerRow = 3, View = Rect, Rows = number (rows that show unscrolled), Scale = k (card px → layout px) }`, all in layout px. **After `apply`, the `Grid` frame's box is exactly `View`.** Board: spots = the CONTRACT's nine + rows at +220, Card 175 × 198, Selected (−11, 0) 200 × 217, View = Rect(40, 268, 680, 958). Touch = `touchGeom` (phone k 0.6, tablet k 0.72) |
| `Layout.inGrid(grid, min: Vector2, size: Vector2)` | `(position: UDim2, size: UDim2)`: a layout-px box as a child of `Grid` (centre position, AnchorPoint 0.5, 0.5, Scale only) |
| `Layout.card(grid, index, selected?, scroll?)` | `(position: UDim2, size: UDim2)` of card `index` (1-based) inside `Grid`, rest or Selected look, `scroll` = layout px the grid has scrolled down |
| `Layout.scrollMax(grid, count)` | layout px the grid can scroll for `count` cards (0 when they fit the View) |
| `Layout.cornerSplats(mode, count, viewport?, opts?)` / `Layout.cornerSplatsOf(grid, count)` | `{ TR, BR, BL = { Center: Vector2, Size: Vector2, Rotation: number } }` in layout px (your §5d spots, following the corner cards of `count` cards; `{}` for 0). Put them in `Grid` with `inGrid` |
| `Layout.glyphs(mode)` | Console: `{ LB, RB, Y, X, B = UDim2 }`: the glyph **centres** in Board Scale (AnchorPoint 0.5, 0.5): LB / RB beside the tabs, Y on TEST's top-right, X on SKINS' top-left, B right of BACK (the preview's spots). `{}` in every other mode |
| `Layout.glyphSize(mode, name)` | `UDim2` (Board Scale, square on the 16:9 board): LB / RB 42, B 44, Y 40, X 34 board px |
| `Layout.toBoard(plan, box)` | `(position: UDim2, size: UDim2)` of a layout-px box `{ x =, y =, w =, h = }` as a child of `Board` (centre position) |
| `Layout.spot(grid, index)` | `Vector2`: slot corner `index` (any index; past the list the rows keep their step) |
| `Layout.problems(plan)` | `{ string }`: top-level boxes off the screen or overlapping (pure; `{}` = clean). Checked: every mode × the importer's 11 sizes + 2520 × 1080 → none |
| `Layout.restore(final)` | puts every part `apply` moved back as authored (removes `WFL_Max` constraints) |
| `Layout.normalize(mode)` | a mode word in any case → the Mode (unknown → Desktop) |
| `Layout.tabSplat(modeOrPlan, viewport?)` / `Layout.testSplat(modeOrPlan, viewport?)` | `(position: UDim2, size: UDim2, rotation)` of the open tab's / TEST's white splat inside its button (Scale of the button): board = your spots (21 px left of the tab, 110 px; TEST 194 px at (870.3, 885.2)); touch = 1.6 × the tab height at its left end, TEST 140 px |

`plan` = `{ Mode, Viewport, Canvas: Vector2 (layout px size), Unit, Pin (board px BACK moves left and coins / gems move right; 0 at
16:9), TitleShown, ShortLabels (touch: DPS / DAMAGE / HEADSHOT / RPM / RANGE / MODE), Boxes = { [name] = { x, y, w, h } }, Text =
{ [role] = max text size in GUI px } (touch only), Grid = grid, TopbarShift (canvas px the left column moved down to clear Roblox's
top bar) }`. Boxes are `{ x =, y =, w =, h = }` (named fields). Box names: `Title, Tabs, Tab1..Tab4, Grid, ItemName, Kills, Stage, TestBtn, Side, SkinsBtn, PassivesBtn, BuyBtn,
Message, Stats, Coins, Gems, BackBtn, Toast, Passives` (Toast / Passives: where your toast and PASSIVES pop-up go; Side's
children are in Side-local px, a tab is in Tabs-local px).

## What `apply(final, mode, opts?)` changes

`opts = { Viewport: Vector2?, Topbar: Vector2? (width, height of Roblox's top-left buttons in GUI px; default
GuiService.TopbarInset at run time, 0 in Edit), Insets: { Left, Top, Right, Bottom }? (the device safe insets; default from the
camera viewport vs the ScreenGui) }`.

- **Every mode:** `Grid` = the View box; `Background` covers the whole screen (also under a notch: it reaches past the safe
  area by the insets).
- **Desktop / Wide:** your frame exactly (`Board` 16:9, every section as authored), plus the **edge pins** whenever the screen is
  wider than 16:9 (D16; the preview pins from 16:9 on, so they grow smoothly and Wide is Desktop past 2:1): `BackBtn` moves left
  and `Coins` / `Gems` right by `Pin` board px, so they keep their authored margins from the screen's edges.
- **Console:** `Board` × 0.92 (title-safe), no pins; glyphs from `glyphs("Console")`.
- **Tablet / Phone:** `Board` = the whole safe area (its UIAspectRatioConstraint takes the screen's aspect); every section moves
  to the three columns of `touchGeom`: the cards (3 across, they scroll), the gun + TEST + side buttons in a row, the stats × 0.6
  (× 0.5..0.6 on phones narrower than the plan's) with **short labels**; `Title` hidden on Phone (D15); labels re-boxed so text
  is the plan's size (stat labels 18.5 px ≈ 14 pt on the plan's phone; `UITextSizeConstraint.MaxTextSize` = the plan's font ×
  Unit); the left column moves down if Roblox's top bar would cover the tabs / title.
- It never edits text, colours, Visible (except Title on Phone and `Stats.BorderSplat` on touch: the preview has none there) or
  anything the binder owns (cards' looks, ink, focus ring). It does place the template's `Card1..Card4` (Card1 = your Selected
  look) at the grid's spots so the template looks right by itself: **re-place your cards after every apply**.
- **Edit guard:** outside a running game, `apply` refuses a `final` that would be saved with the place (every ancestor
  Archivable) and returns the plan with `Skipped = true` + a warning: lay out a copy under a non-Archivable holder (or
  pass `opts.AllowTemplate = true`). In a live game it always applies.
- Each part it moves keeps its authored values in attributes (`WFL_P` Position, `WFL_S` Size or BaseSize, `WFL_V` Visible,
  `WFL_M` MaxTextSize), written the first time; going back to a board mode restores them. FitLine labels get `BaseSize`
  written with their Size and are re-fitted through `Client.UI.UiScale.FitLine` (the FinalSettings lesson: UiScale.Attach
  snaps a FitLine label back to `BaseSize` on every resize).
- Clones of `Title` / `ItemName` the binder makes for its text roll (any Board child whose name starts with `Title` /
  `ItemName`) get the same box.

## Touch targets and text (for the specs)

- Visible sizes on the plan's phone (844 × 390): tabs 98 × 44 px = 34 pt, TEST 210 × 64 px = 49 pt, side buttons 145 × 56 px =
  43 pt, BACK 176 × 58 px = 45 pt (PLAN §6). The ≥ 44 pt reach comes from **UiFx's hit area**: any button wired through
  `UiScreens.Fx` / UiFx gets a transparent `UiFxHitArea` TextButton up to `MinTouchSize` (44) on touch devices (runtime only).
- Text on the plan's phone: stat labels 14.2 pt, values ≈ 25 pt, TEST 27.7 pt, BACK 21 pt, side buttons 16 pt. On phones whose
  safe area is narrower than 2.16 : 1 the canvas is narrower and the stats shrink to × 0.5, so text stays ≈ 13.7–14 pt.
