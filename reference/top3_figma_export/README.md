# Top3 import (Figma 1217:883 → Studio), 2026-10-21

The request (user, 2026-10-21, via the Top 3 lead): "Studio is open, build this entire plan. 1. Import from figma into
Roblox Studio 2. Make sure everything is under the WIP Place owned by Night X Liam." Plan: `../top3_show/PLAN.md` §2;
the part names come from `../top3_show/build/CONTRACT.md` ("Import names"). This folder is session **t3-import**'s
record; the runtime template and the binder are t3-screen's (`../top3_show/build/screen/CHANGES.md`).

- **Node:** Figma "Splatoon UI" (`6bTQxv11dp3IMSu63qjgwm`) › InkShot (`863:146`) › GROUP **Top3** `1217:883`,
  1920 × 1080 at (2296, 7033). Children: `Background` (the baseplate screenshot, a stand-in for the 3D world: **not
  imported**), `Version`, and three 375 × 208 place groups: `1stPlace` 1217:1517 at (790, 791) = **First**, `2nd Place`
  1217:1518 at (1277, 669) = **Second** (right), and a second `2nd Place` 1217:1581 at (303, 669) that reads "3rd" =
  **Third** (left). No page-level overlays. Bounds re-read after the build: unchanged (191 layers, 19 texts).
- **Built:** `StarterGui.UI.Drafts.Top3Screen_Import` in the WIP place (116196356143708), `Enabled = false`, not live.
  Nothing outside Drafts was touched (the live `StarterGui.UI.Top5PlayersScreen` is untouched).
- **Pipeline:** the `figma-roblox-ui-import` skill **without `--board`** (HUD style: each place section keeps its own
  aspect lock at its design spot; the binder moves the plates at runtime). `make_params.py` → `params.json` →
  `planner_tree.js` (tree preview) → `planner_run.js` (2× TEMP sprite sheet + stored plan) → `plan_raw.lua` (stored plan
  **MATCH**, len 5022, hash 2083564824) → `fix_plan.py` → `plan_fixed.lua` → `prepare.py` (`prepare.json`) →
  `final/R1-R6.png` → 6 uploads (`uploads.json`) → `build.lua` (**25309 bytes / 4247457452**).

## Tree (what each part is)

```
Top3Screen_Import  ScreenGui  DesignWidth 1920, DesignHeight 1080, Figma "1217:883 Top3", DeviceSafeInsets, Enabled false
  Scaler           LocalScript (the standard one: UIStroke thickness / big text follow the screen at runtime)
  Screen           Frame, full screen
    Version        TextLabel "v12544 (BETA) • United States • 31ms" (black, 0.62 transparent; 520 px wide, centred)
    First          Frame 375 x 208, centre (977.5, 895)  = Figma 1stPlace (790, 791)     [UIAspectRatioConstraint]
    Second         Frame 375 x 208, centre (1464.5, 773) = Figma 2nd Place (1277, 669)  [UIAspectRatioConstraint]
    Third          Frame 375 x 208, centre (490.5, 773)  = Figma "2nd Place" that reads 3rd (303, 669)
      (each place section:)
      Plate        Frame 375 x 100 at the section's top (Figma Group 516's box, droplets included)
        Drop1..Drop5  ImageLabels at their Figma spots, drawn BEHIND the goo (Figma's order); they fly out at runtime
        Goo        ImageLabel 370 x 93, centre (184, 55.5): Outline + Body + Bar + Waves + Bar Line + Gloss, one picture
      Splatters    Frame { Shadow, Text } "137 Splatters"  white            360 wide, centred at x 183.5, y 111.1
      Lifetime     Frame { Shadow, Text } "36,203 Lifetime" gold gradient   360 wide, centred at x 182.5, y 152.1
      Title        Frame (row on the bar, left edge x 83 for First / 75 for Second, Third; right edge x 355)
        PlaceWord  Frame { Shadow, Text } "1st" / "2nd" / "3rd"  (Fredoka 30 → TextSize box 34.7), left aligned
        PlayerName Frame { Shadow, Text } "LIAMBORN" white, 220 wide, left edge x 135 of the section
      Using        Frame (row, left edge x 75, 293 wide)
        Label      Frame { Shadow, Text } "Using " white, left aligned
        Weapon     Frame { Shadow, Text } "“InkBlaster”" #FFFFFF → #999999 (the Common look), 220 wide, left edge x 148
```
(x / y in design px from the place section's top-left at 1920 × 1080. Every GuiObject has AnchorPoint 0.5, 0.5, so
Positions are centres; sizes are Scale of the parent. Built counts: Frame 30, ImageLabel 18, TextLabel 37.)

**Texts** (the skill's TextFrames): each text with Figma's drop shadow is a Frame named for the part holding two
TextLabels: `Shadow` (ZIndex 1, 1.5 px lower, #0A0A12 at 0.1 transparency, its own 2 px #0A0A12 UIStroke) and `Text`
(ZIndex 2). Set **both** `X.Text.Text` and `X.Shadow.Text` when changing a text. FredokaOne (Roblox has no Fredoka
Bold), TextScaled, box height = 1.155 × the Figma px (25 → 28.9, 30 → 34.7), attribute `FitLine`. Outline =
UIStroke 2 px #0A0A12, Contextual, attribute `BaseThickness` 2 (the Scaler scales it with the screen). Letter spacing
(0.54 px) is not reproduced (Roblox has none). Gradients are UIGradient on `Text`, Rotation 90 (top → bottom):
place words gold #FFE100 → #EDA600 / silver #FFFFFF → #7C7C7C / bronze #FFCF55 → #7B5301; Lifetime #FFE100 →
#EDA600; Weapon #FFFFFF → #999999. For the rarity colour, change `Weapon.Text.UIGradient.Color` (or remove the
gradient and set `TextColor3`).

**Text boxes widened for runtime values** (`fix_plan.py`): Splatters / Lifetime are centred and 360 px wide (counts
grow); PlayerName and Weapon keep their left edges and are 220 px wide (the Title / Using rows widened with them).
Figma centres the Title pair and the Using pair by hand; a different name or gun changes their widths, so the binder
should re-centre each pair from `TextBounds` if it wants them centred.

## Pictures → asset ids (`uploads.json`)

| Key | Part | Size (2×) | Asset id |
|---|---|---|---|
| R1 | Plate.Goo (×3) | 740 × 186 | rbxassetid://85477866584058 |
| R2 | Plate.Drop1 (×3) | 48 × 42 | rbxassetid://105458056438110 |
| R3 | Plate.Drop2 (×3) | 34 × 26 | rbxassetid://122308647784163 |
| R4 | Plate.Drop3 (×3) | 32 × 28 | rbxassetid://87607350223209 |
| R5 | Plate.Drop4 (×3) | 32 × 26 | rbxassetid://132447683076637 |
| R6 | Plate.Drop5 (×3) | 34 × 30 | rbxassetid://86143934916373 |

18 pictures, 6 uploads: the three plates are the same art (every merge exact, mean diff < 0.5/255; R7-R18 → R1-R6 in
`pieces.json`). All six ids loaded in Studio (`ContentProvider:PreloadAsync` → Success for each). Full colour (no
tint): the goo keeps its orange; recolour by swapping the picture, not ImageColor3.

## Scaling (phone, tablet, console, PC)

No Board: First / Second / Third / Version each sit at their design centre in screen scale with a
UIAspectRatioConstraint (FitWithinMaxSize), so they keep their shape on every screen and spread with the width on
ultrawide. DeviceSafeInsets keeps them out of notches. At runtime the binder places each plate on its player's feet.

## Checks (make_checks.py: post_build / probe / inner / preview)

- Build: `anchors not 0.5,0.5: 0`, no MISSING ASSETS. post_build removed 37 UITextSizeConstraints (FitLine labels).
- probe, 11 sizes (iPhone SE 667×375 … 4K 3840×2160): **0 sections off screen, 0 new overlaps** (no design overlaps),
  **max section error vs Figma 0.00 px** at 1080p, 19 labels, **none squeezed**.
- inner: 49 planned parts, 85 boxes checked, **worst 0.00 px**, none missing, no ImageLabel without an image.
- Visual: `studio_preview.jpg` (preview copy at 1249 × 721, destroyed after the capture) and `compare.jpg` (Figma
  above, Studio below): plates, droplets, gradients, outlines and spots match; FredokaOne's glyphs differ slightly from
  Fredoka Bold. `check/plate_sim.png`: the First plate composited locally from the final pictures vs Figma's render
  (mean 1.4/255 where the composite is opaque).

## Unexpected / lessons

- **Planner bug (skill):** a flattened GROUP whose children are `move`d out (the droplets) is measured on the clone
  AFTER the droplets are removed, and a Figma group shrinks to its remaining children (top 791 → 801), but the picture
  is placed in the full group's space: the Goo came out 10 px too high (9.9995 px, the same on all three plates).
  Fixed here in `fix_plan.py` (Goo cy 45.5 → 55.5) and caught by `check/plate_sim.png`. The skill's `planner.js` is
  unchanged: the fix there is to measure the clone's shift (box before vs after removing children) and add it to
  `inNode` for GROUP nodes (frames don't shrink).
- `upload_image` with 3 images closed the connection (one or two per call, then three, went through). A blocking
  `PreloadAsync` in `execute_luau` also closed it; the same check in `task.spawn` writing to `_G` worked.
- Two other "TEMP import sheet (delete me)" pages (1232:2, 1233:2) appeared in the Figma file during this import from
  other sessions; left alone. Ours (1231:2) is deleted.

## Not done here

- Not wired and not live: t3-screen builds the runtime template `Drafts.Top5PlayersScreen_Top3` from this draft (plus
  the live LOBBY button and XP strip) and the `Top3Screen` binder; the lead swaps it in.
- No drips on the goo plate (owner pick); the droplets have no motion here (the binder flies them out).
