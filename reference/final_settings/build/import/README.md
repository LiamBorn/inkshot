# FinalSettings import: Figma "FinalSettings · Build" → `Drafts.SettingsScreen_Final`

2026-11-02, import session of the FinalSettings build (contract: `../CONTRACT.md` §3).

**Request:** the user asked to "implement the SettingsPlan into Studio under the WIP place": every frame imported from Figma, scaled for mobile, console and PC, without the Account page. This session's part:
1. build a Figma frame whose layers import to the contract's template tree;
2. import it with `figma-roblox-ui-import --board` into `StarterGui.UI.Drafts.SettingsScreen_Final`;
3. write this README.

**Status:** built and checked. Not live (the lead's go-live job). The live `UI.SettingsScreen` is untouched (still `Design = "InkShot"`).

## 1. The Figma frame

**`1549:38` "FinalSettings · Build"** sits on page InkShot at (8188, 8844), 1920 × 1080, right of FinalSettings Account. It is a new FRAME (clips content); the user's five pages (`1467:618`, `1508:44`, `1508:229`, `1508:522`, `1508:941`) were only read.

- **Shell:** clones of FinalSettings General `1467:618`, renamed to the contract names.
  - `Background` (base blue + icon pattern) and `Fades` (both pattern fades + the panel shadow) are 1920 × 1080 clipping frames. Each imports as one picture.
  - `Panel` = Group 529: the black body, the white rough border and the fine-halftone `Panel Texture`.
  - `ScrollBar` is the Controls page's `Scroll Bar` (`1508:933`); General has none.
  - `List` is the pages' `List Mask` box (see §3).
- **Splats:** each splat (Splats Behind, Splats On Border, Splats Rail) is now one frame turned by the splat's rotation. Inside it sit the alpha-mask image and the green `Ink` rect, both upright. They look the same, and the import gets an upright picture plus a `Rotation`. Centres and turns match the pages exactly:

  | Splat | Centre | Size | Figma turn |
  |---|---|---|---|
  | TopLeft | 520, 140 | 190 | −18° |
  | TopRight | 1640, 128 | 130 | 75° |
  | BottomRight | 1770, 948 | 190 | 32° |
  | BorderSplat | 507, 940 | 120 | −40° |
  | SelectedSplat | 24.8, 210.8 | 147 | 9° |
- **Rail:** 4 tab frames (no Account). Each tab holds:
  - `Glow`;
  - `Inactive`, the dark panel, taken from a page where that tab is not selected (General's from Audio `1508:226`);
  - `Active`, the banner plus `Tab Texture` (bold halftone), taken from the page where that tab IS selected (General `1467:733`, Audio `1508:222`, Graphics `1508:515`, Controls `1508:934`);
  - `Label`, as General shows it;
  - `Arrow`, from each tab's own page.
- **Glows:** every green drop shadow is a separate `Glow` layer behind its shape: a copy of the shape with a layer blur of the same radius, at the shadow's alpha. The shape lost its drop shadow. This covers the active tab, SAVE, the selected option and the ON pill. A render diff against General shows the split is exact (§5).
- **Prototypes** (in `List`), laid out 4 px apart so all six fit inside the list clip:

  | Prototype | Source |
  |---|---|
  | SliderRow | General Music |
  | ToggleRow | General Camera Shake (ON), plus Show FPS's OFF label (hidden) |
  | PickerRow | General Graphics Quality: one dark option (LOW) and the selected one (AUTO) |
  | KeyRow | Controls Shoot `1508:698` |
  | HeaderRow | Graphics `Section Crosshair` in a 1342 × 44 row (the preview's header height), plus the Controls key-binds hint (hidden) |
  | PreviewRow | Graphics `Setting Crosshair Preview`; its preview box became a frame holding the crosshair |

## 2. The built template

`StarterGui.UI.Drafts.SettingsScreen_Final` holds 10 ImageButtons, 35 ImageLabels, 28 TextLabels and 34 Frames. Every GuiObject is anchored 0.5, 0.5.

ScreenGui settings:
- `Enabled` false, `IgnoreGuiInset` true, `ZIndexBehavior` Sibling, `ScreenInsets` DeviceSafeInsets, `ResetOnSpawn` false, `DisplayOrder` 0 (the same as the live SettingsScreen).
- Attributes: `Design = "Final"`, `DesignWidth = 1920`, `DesignHeight = 1080`, `Figma = "1549:38 FinalSettings · Build"`, `Note` (points here).

The full tree with every part's board rectangle (left, top, width × height at 1080p), image id, tint, transparency and rotation is in **`tree.txt`**. In short:

```
SettingsScreen_Final  (+ Scaler LocalScript)
  Screen
    Background                  ImageLabel on Screen, ScaleType Crop, ZIndex 0: covers the whole screen at any aspect
    Board                       1920 x 1080, aspect-locked, centred
      Fades                     [0, 0, 1920 x 1080]
      PanelSplats               > TopLeft, TopRight, BottomRight  (white splat, ImageColor3 #49F365, Rotation 18 / -75 / -32)
      Panel                     [499.9, 128, 1402 x 819]  (the panel 505.5, 134, 1389.7 x 806.7 + its outside stroke)
      BorderSplat               (Rotation 40)
      Header                    > Title, Subtitle, Divider
      List                      [515.75, 272, 1369.9 x 546], ClipsDescendants
        Prototypes              Visible = false
          SliderRow             > Bg, Title, Desc, Track, Fill, Knob, Value
          ToggleRow             > Bg, Title, Desc, Glow, Pill, Knob, OnLabel, OffLabel (hidden)
          PickerRow             > Bg, Title, Desc, Option (Art, Label), OptionSelected (Glow, Art, Label)
          KeyRow                > Bg, Title, Desc, Keycap > Lip, Face, Label
          HeaderRow             > Label, Rule, Hint (hidden)                       1341.9 x 44
          PreviewRow            > Bg, Title, Desc, PreviewBox > Crosshair > LineLeft, LineRight, LineTop, LineBottom, Dot
      ScrollBar                 [1877.6, 272, 6 x 136.6]
      Footer                    > Version, Reset (Art, SureArt (hidden), Label), Save (Glow, Art, Label)
      Back                      > Art, Label                 [17.05, 969.95, 265.3 x 83.5]
      Rail                      [16.82, 144.75, 401.41 x 589.2]
        SelectedSplat           centre (8.03, 66.05) in the Rail, 147 x 147, Rotation -9
        TabGeneral / TabAudio / TabGraphics / TabControls   > Glow, Inactive, Active, Label, Arrow
```

Contract coordinates, as built:
- Panel 505.5, 134, 1389.7 × 806.7 (the `Panel` picture adds the 5 px border and a 1 px margin);
- Rail x 16.82, width 401.41;
- Back 17, 970, 265.3 × 83.5;
- Reset 1479.1, 846, 177 × 55.7;
- Save 1663.4, 846, 177 × 55.7.

## 3. Notes for the screen and rows sessions

- **List box = the Figma `List Mask`, not the contract's 530..1872 × 286..818.** It is (515.75, 272) 1369.9 × 546.
  - The preview engine clips exactly there too (`L.x − 14`, `clipTop 272`, `clipBottom 818`).
  - Rows sit at List x 13.96, and the first row's top is at List y 13.68.
  - The 14 px side margin keeps the rows' drop shadows unclipped; the 272 top lets M1 / M2 rows slide down 16 px without being cut.
- **Tabs keep one box size.** Every tab button is 401.41 × 144.07 (the selected size), top-aligned at the General layout: tops 144.75 / 311.6 / 450.8 / 589.8.
  - `Inactive` (401.4 × 117.7 + its shadow) and `Active` (401.4 × 144.1) both sit at the tab's top-left. The children are in Scale, so resizing the button would stretch them. Restack positions instead (preview: top 144.75, gap 21.695, selected 144.07, others 117.73) and cross-fade the arts.
  - The selected tab shows `Glow`, `Active` and `Arrow`; the others show `Inactive` (General's `Inactive` is hidden; the others' `Glow`, `Active` and `Arrow` are hidden).
  - **Label looks:**
    - selected: left-aligned, left edge 27.45 from the tab's left, centre 75.3 from its top, FredokaOne box 46.2 tall (Figma 40), white;
    - not selected: centred on the tab, centre 60.3 from its top, box 53.1 tall (Figma 46), #C8C8C8.
  - Arrow: 41 × 48 picture centred 361.0, 73.7 in the tab (Figma 28.4 × 41.6 at 348.2, 49.2 + its shadow).
  - **`Box` attributes** (added at fs-screen's request): every tab's `Glow`, `Inactive`, `Active` and `Arrow` carry `Box = Rect.new(x, y, x + w, y + h)`. Read it as `Box.Min` + `Box.Width / Height`. The values are in tab px from the tab's top-left, so they hold at either tab height (the art is top-aligned):

    | Part | x | y | w | h | Note |
    |---|---|---|---|---|---|
    | Glow | −16 | −16 | 434 | 177 | the preview's `tab_active.png` box + 1 px |
    | Inactive | −6 | −1 | 414 | 132 | the preview's `tab_inactive.png` box + 1 px |
    | Active | −1 | −1 | 404 | 147 | the banner only, no glow |
    | Arrow | 340.5 | 49.7 | 41 | 48 | |
  - **`tab.Active` is the `GuiObject.Active` property** (a boolean), not the art: always use `tab:FindFirstChild("Active")`.
  - **Every label in the template is a plain TextLabel**: TextScaled, one line, attribute `FitLine`. There is no `Frame > Text + Shadow` holder, because no Figma text here has a drop shadow. The box height is the text size (46.2 for the 40 px selected look, 53.1 for the 46 px one), so resize the TextLabel itself.
- **SelectedSplat** is the full 147 px splat. Its left lobes hang ~49 px past the board's left edge.
  - Figma hides them with the frame clip; Roblox doesn't clip the Board. At 16:9 they are off-screen; on wider screens, TV (board ×0.92) and phones they show behind the tab.
  - The preview clips the splat to the board (Figma's 440 × 1080 `Board Clip`; plan-session note). To match it, wrap `SelectedSplat` at bind in a ClipsDescendants Frame spanning board x 0..440. In Rail space that is x −16.82, width 440, y −144.75, height 1080.
  - The template keeps `Rail > SelectedSplat` direct, as CONTRACT §3 says, so this wrap is not in it.
  - Every tab has the same left edge, so moving the splat to a tab only changes Y: tab top + 66.
- **Glows** are white pictures with `ImageColor3` #49F365, so they can turn red.
  - At rest, `ImageTransparency` is the Figma shadow alpha: tab 0 (alpha 1), Save and OptionSelected 0.61 (0.39), ToggleRow 0.45 (0.55).
  - The toggle's `Glow` is a ToggleRow child just before `Pill`. A Roblox child always draws over its parent, so it can't live inside `Pill`.
- **Recolourable arts:**
  - `Tab*.Inactive` (#1A1A1A) and `Reset.Art` (#262626) are white pictures with a black drop shadow. Tween `ImageColor3` lighter for "art lightens" (M3); the shadow stays black.
  - `Option.Art` #1A1A1A, `OptionSelected.Art` / `Save.Art` #49F365, `Back.Art` / `SureArt` #FF3D5E, `Keycap.Lip` #8C8C8C and `Keycap.Face` white (one picture) are tinted white pictures too. `Tab*.Active` (green + peach inner shadow + halftone) and the `Arrow` are coloured pictures.
- **SureArt** is BACK's red art scaled to the RESET size (the preview uses `back.png` the same way). It is hidden and sits between `Art` and `Label`. The RESET label is centred on its button.
- **Toggle geometry** (row px): Pill 102.48 × 41.28 at row x 1208.5; Knob 40 at pill x + 61.4 (ON) or pill x + 1 (OFF, the preview's `px + 1`). The Figma text tops are `OnLabel` at pill + (19.56, 11.45) and `OffLabel` at pill + (51.36, 11.86), the same as the preview. The template is in the ON state.
- **HeaderRow** is 1341.9 × 44 (the preview's board header height), with no fill and no clip.
  - `Label`: left 22.8, 20 px Bold #C8C8C8.
  - `Rule`: 1.9 px #333, from x 153.8 to 1319.9.
  - `Hint`: hidden, right-aligned, ending at x 1319.9, 15 px #8A8A8A. When it shows, end the rule 16 px before the hint (as the preview does).
- **PreviewRow** is 150 tall. `PreviewBox` is 320 × 118 at row x 991.1, y 16: UIGradient #7CB6E2 → #3A648C (top to bottom), a 1.5 px inner white UIStroke at 0.82 transparency, corner 10, ClipsDescendants. It holds a static crosshair made of native frames (white, 1.5 px black outline at 0.2): replace it or drive it.
- **Text** is FredokaOne at 1.155 × the Figma size (TextScaled; one-line labels carry `FitLine`). Sample-word boxes were widened: titles and descriptions 700 wide from their left edge, the header title 800, the subtitle 900, the version line 500, option and key labels to their art.
- **Prototypes** is `Visible = false`; the rows inside are visible, so clones show as they are.
- **Background** is on `Screen` (inside DeviceSafeInsets). On notched phones the touch layout may want to grow it under the insets, e.g. `Size = UDim2.new(1, insetX * 2, 1, insetY * 2)`.

## 4. Pictures → asset ids

35 pictures became 18 uploads: duplicates were merged, and render-noise twins across the four tabs too (premultiplied mean diff < 0.5 / 255). All 18 ids preload with `Success` (checked on ImageLabel instances).

| Key | Asset id | Used by | Pixels | Note |
|---|---|---|---|---|
| R1 | 110647811248106 | Background | 1024 × 576 | base blue + icon pattern |
| R2 | 117812127000640 | Fades | 1024 × 576 | panel / tab pattern fades + panel shadow |
| R3 | 130896131250780 | TopLeft, TopRight, BottomRight, BorderSplat, SelectedSplat | 384 × 384 | the Map Voting voter splat (`c0c1118a`), white; tint #49F365 |
| R6 | 90444110589975 | Panel | 1024 × 598 | body + rough border + fine halftone (capped at 1024) |
| R8 | 97135332749271 | ToggleRow.Glow | 256 × 134 | white, tint #49F365 |
| R9 | 80566759778194 | Option.Art | 230 × 96 | white, tint #1A1A1A |
| R10 | 129600683908912 | OptionSelected.Glow | 346 × 176 | white, tint #49F365 |
| R11 | 79273538849861 | OptionSelected.Art | 286 × 116 | white, tint #49F365 |
| R12 | 102511194958073 | Keycap.Lip, Keycap.Face | 252 × 96 | white; Lip tint #8C8C8C |
| R14 | 122113390874124 | Reset.Art | 382 × 140 | white + black shadow, tint #262626 |
| R15 | 78669665099177 | Reset.SureArt | 358 × 116 | BACK's art at RESET size, white, tint #FF3D5E |
| R16 | 138103285086085 | Save.Glow | 418 × 176 | white, tint #49F365 |
| R17 | 107433694705287 | Save.Art | 358 × 116 | white, tint #49F365 |
| R18 | 136020789390784 | Back.Art | 536 × 172 | white, tint #FF3D5E |
| R20 | 86842883508595 | Tab*.Glow | 868 × 354 | white, tint #49F365 |
| R21 | 114880699656765 | Tab*.Inactive | 828 × 264 | white + black shadow, tint #1A1A1A |
| R22 | 126200690575242 | Tab*.Active | 808 × 294 | green banner, inner shadow, bold halftone |
| R23 | 91502305127071 | Tab*.Arrow | 82 × 96 | white arrow + shadow |

The splat is a fresh 384 px upload. The plan suggested reusing MapVotingScreen's `104354803303416`, but that one is only 256 px, too soft for a 190 px splat at 1440p and 4K.

## 5. Checks

**Figma:**
- The Build frame vs General `1467:618`, outside the list area (where the prototypes replace General's rows): mean |diff| 0.3–0.5 / 255 per region, max 15.
  - Rail and active-tab glow: max 12.
  - SAVE glow: max 4.
  - Panel splats: max 14 (the top-left splat now draws over the tab fade's soft edge).
  - BACK: 0.
- The pages' bounds are unchanged after the import, and the TEMP sheet page is deleted.

**Pipeline:**
- Plan copy verified: `plan_hash.py` MATCH, 8925 chars, hash 1824604590.
- Whitened pictures × their tints vs the coloured exports: max 3.2 / 255 (glows), 1.0 (grey arts).
- `build.lua`: 30,237 bytes, checksum 3066397373.

**Studio** (Edit mode, filtered work only, no playtest):
- Build: `Frame=32, ImageButton=10, ImageLabel=35, TextLabel=28 | anchors not 0.5,0.5: 0`, no missing assets.
- `probe.lua` (5535 bytes / 356114897): at all 11 sizes no section is off screen and there are no new overlaps; max section error vs Figma 0.00 px; 28 labels, none squeezed. Background is checked too.

  | Size | Pixels | Scale |
  |---|---|---|
  | iPhone SE | 667 × 375 | 0.35 |
  | iPhone 15 safe | 734 × 372 | 0.34 |
  | Android 20:9 | 844 × 390 | 0.36 |
  | iPad 4:3 | 1024 × 768 | 0.53 |
  | iPad Air | 1180 × 820 | 0.61 |
  | Console 720p | 1280 × 720 | 0.67 |
  | Steam Deck | 1280 × 800 | 0.67 |
  | PC 1080p | 1920 × 1080 | 1.00 |
  | 21:9 | 2560 × 1080 | 1.00 |
  | Ultrawide 1440 | 3440 × 1440 | 1.33 |
  | 4K | 3840 × 2160 | 2.00 |
- `inner.lua` (3016 bytes / 2781566246): 105 of 105 planned parts checked, worst 0.00 px, none missing, every ImageLabel has its image.
- Capture: `captures/studio_preview_1464x640.jpg`, an unsaved preview copy with the prototypes shown, then destroyed.
  - `compare.jpg` stacks the Figma render over the Studio board: same layout, mean |diff| 4.4 (JPEG + a 0.59× viewport).
  - The viewport is wider than 16:9, so the capture also shows the Crop background and the SelectedSplat beyond the board edge.

## 6. Not done, and things to know

- **Not live, no binder:** the go-live (swap / rollback) is the lead's; the screen and rows sessions bind it.
- **No 9-slice:** the preview stretches option, key cap and button art the same way (fixed key-cap width 124; options grow ~uniformly). Touch steppers stretching the option art 2× wide would distort its rough edge; slice there if it shows.
- **The Panel picture** is 1024 px wide for a 1402 px part (Roblox's cap). The white border is slightly soft from 1440p up.
- **On screens wider than 16:9** the fades end at the board edge with a faint step. The preview's ultrawide video does the same (`bg_fades.png` drawn at 1920 × 1080 on the board).
- **The top-left panel splat** now draws over the soft edge of the tab fade (in Figma it is under it): max 14 / 255 there.

## 7. Files

| File | What it is |
|---|---|
| `make_params.py` → `params.json` | the planner's params (keep PanelSplats split; 10 buttons) |
| `planner_run.js`, `planner_sheet.js` | the planner as run (tree, sheet + store) |
| `plan_raw.lua`, `rects.txt` | the planner's plan (hash-checked) and sheet rects (R1 / R2 without the 1 px margin) |
| `fix_plan.py` → `plan_fixed.lua` | every plan change, listed in its docstring |
| `prepare.json`, `prepare.py` (the skill's) | → `final/`, `pieces_prepare.json`, `plan.lua` |
| `post_prepare.py` | tab-twin merges + whitening (with colour checks) → `pieces.json` |
| `uploads.json`, `assets.json` | picture keys → asset ids |
| `build.lua` | what built the draft |
| `post_build_final.lua` | FitLine caps off, Background → Screen, attributes |
| `probe.lua`, `inner.lua`, `preview.lua`, `post_build.lua` | the checks (probe / inner adapted for Background on Screen) |
| `tree.txt` | the built tree with rectangles |
| `figma/` | Figma renders: `build_frame.png`, `general_crop.png`, `diff_build_vs_general.png` |
| `sheet.png`, `raw/` | the 2× sprite sheet and the raw image fills (named by SHA-1) |
| `captures/`, `compare.jpg` | the Studio capture and the Figma-over-Studio comparison |
| `CHANGES.md` | what changed in Studio and Figma, with checksums and rollback |
