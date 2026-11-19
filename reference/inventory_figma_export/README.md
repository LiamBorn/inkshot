# Figma "Inventory" (797:159) → WIP `StarterGui.UI.Drafts.InventoryScreen_Import` (2026-10-14)

## The request

> Please import Inventory UI Frame inside of Studio made inside of figma its located inside of the Splatoon UI and
> within the page of GameplayHUD. … 1. Make sure all the frames are editable within Studio 2. Make sure its scaled for
> all devices consisting of: Console, PC, and most importantly Mobile/phone & Tablet 3. Make sure I or you can scale
> them if needed 4. Make sure the anchor point is set to 0.5 & 0.5. This will be for replacing the previous Inventory
> you worked on

"Inventory" is a GROUP (797:159, 1920×1080 at 2918, 10788 on Gameplay HUD). Its Background (797:160, a mock baseplate
screenshot) is skipped. **Page-level overlays:** the four buttons under the Koi Crate card (Contents/View, Use x1,
Use x5, Use x10 = 803:843 / 803:865 / 803:879 / 803:893) are page siblings laid over the group, not its children;
they are built inside `CrateCard` (planner `move`).

## Built

`Drafts.InventoryScreen_Import` (Enabled = false, DeviceSafeInsets, IgnoreGuiInset). 215 parts: 61 Frames (incl.
Screen and Board), 23 ImageButtons, 79 ImageLabels, 52 TextLabels. **Every GuiObject anchored 0.5, 0.5** (builder: 0
exceptions). The live `StarterGui.UI.InventoryScreen` is untouched.

```
Screen
  Board                         one centred 16:9 board (UIAspectRatioConstraint 1.778, FitWithinMaxSize): every section
                                sits on it, so the panels stay lined up on phones, tablets, consoles and ultrawides
    Heading                     top: Plate (dark, 15 % see-through, corner 20), Icon (crate picture), Title "Inventory",
                                Description (2 lines, grey)
    CrateCard                   bottom left (600 x 400)
      Plate, Title "Koi Crate" (centred), Icon (the crate), Count "x2"
      CloseBtn                  (ImageButton) red button, see "Buttons" below
      ContentsBtn               (ImageButton) blue  : Caption "Contents" + Label "View"
      Use1Btn / Use5Btn / Use10Btn   (ImageButtons) green : Caption "Use" + Label "x1" / "x5" / "x10"
    CloseBtn                    (ImageButton) the big red X next to the heading (closes the inventory)
    SideBar                     left column
      SideBtn1 / SideBtn2 / SideBtn3   (ImageButtons) round wells with the "+" Icon
      ProfileBtn                (ImageButton) round well with the avatar Icon (clipped to the circle)
    Grid                        under the heading
      Row1: Slot1 … Slot6 / Row2: Slot7 … Slot12      (ImageButtons)
        Card                    the tile (clear → black gradient, grey rim)
        Icon                    the crate picture
        ItemName "Koi Crate"    left, black outline
        Count "x2"              top right, right-aligned (grows to the left)
    OddsCard                    bottom right (600 x 400)
      Plate, Title "Your Odds", CloseBtn (red)
      List
        Row1 … Row5
          Plate                 grey → clear gradient
          Thumb > Back (the small blue button face: OuterLine, Glow, Main, InnerLine, Shine) + Icon (crate)
          Info > Highlight (cyan glow), WeaponName "AK - 47" (cyan/blue gradient text), Description, Chance "2.67%"
        ScrollBar               white pill at the right
```

### Buttons (CloseBtn, ContentsBtn, Use1/5/10Btn, and each row's Thumb.Back)
Each is split into its Figma layers, bottom to top:

| Part | What | Native? |
|---|---|---|
| `Glow` | the soft coloured blur around the edge (Figma "Blur") | picture |
| `OuterLine` | 2.5 px black outline | Frame + UIStroke |
| `Main` | the face colour (red / blue / green gradient) | Frame + UIGradient + UICorner |
| `InnerLine` | the light inner rim | picture |
| `Shine` | the diagonal gloss bands + checker halftone | picture |
| `Icon` / `Caption` / `Label` | the X, or the two texts | picture / TextLabels |

- **Overlay layers baked:** in Figma, `InnerLine` and `Shine` are OVERLAY blends over `Main`. Roblox has no blend
  modes, and exported alone they come out flat white (the button looked washed out). `prepare.py` (`overlay_bake`)
  re-colours each one: same alpha, colour = Figma's overlay result over that button's own Main gradient (sRGB maths,
  checked against Figma's render: 2.6 / 255 mean difference; `check/cmp_buttons.png`, Figma left, rebuilt right).
  So they are drawn per colour (red, blue, green, row-thumb blue).
- **Recolouring a button:** change `Main.UIGradient.Color`; the Glow / InnerLine / Shine pictures keep the old hue,
  so also set their `ImageColor3` (multiplies) or hide them, e.g. a grey "locked" Use button = grey Main + hidden Glow.

### Pictures (19 uploads; copies share one id)

| Picture | Used by | Asset |
|---|---|---|
| Koi crate (Figma's full-size source, 768 px) | CrateCard.Icon, every Slot Icon, every row Thumb Icon | `rbxassetid://84947905280829` |
| Heading crate (512 px) | Heading.Icon | `rbxassetid://90150929715405` |
| "+" (256 px) | SideBtn1-3 Icon | `rbxassetid://112082668819440` |
| Avatar (clipped round) | ProfileBtn.Icon | `rbxassetid://92063369713669` |
| Slot tile | every Slot Card | `rbxassetid://131926911594769` |
| X glyph | all three CloseBtn Icons | `rbxassetid://135398451642091` |
| Red Glow / InnerLine / Shine | CloseBtns | `117737696585750` / `98292212274517` / `130620987260314` |
| Blue Glow / InnerLine / Shine | ContentsBtn | `122026429802342` / `85922957455515` / `128082005652414` |
| Green Glow / InnerLine / Shine | Use1/5/10Btn | `88889632781673` / `131126443926150` / `102808344424804` |
| Thumb Glow / InnerLine / Shine | row Thumb.Back | `138337591847125` / `95761662137773` / `122403200466898` |
| Name highlight | row Info.Highlight | `123713155504696` |

Full map in `assets.json` (picture key → id) and `pieces.json`.

## Scaling (mobile, tablet, console, PC)

- Everything is in **Scale** units inside the aspect-locked Board, so the whole screen grows / shrinks with the
  device and keeps the Figma proportions; DeviceSafeInsets keeps it clear of notches.
- The `Scaler` LocalScript keeps outlines (UIStroke `BaseThickness`) proportional to the screen and lets one-line texts
  (`FitLine`) pass Roblox's 100 px cap on big screens (BigText UIScale).
- **Resizing by hand:** with AnchorPoint 0.5, 0.5 a part grows / shrinks around its centre. Change a section's
  `Size` (Scale) to resize it with everything inside; or add a `UIScale` to a section (e.g. `Board.Grid`) to scale it
  and its contents in one number. Avoid adding a second UIScale to buttons once UiFx binds them (it adds `UiFxScale`).

## Pipeline

The figma_import kit (`../figma_import/`), as in `../lobyhud_export`:
1. **Plan:** `make_params.py` → `params.json` + `planner_run.js` (use_figma). Renames by id, scoped maps (Base → Glow /
   Shine; slot, card and row parts), `move` (the 4 page-level buttons into CrateCard; each X icon out of its masked
   shine; each slot's Pfp up to its row, its one-child wrapper `skip`ped), `groups` (SideBar, Grid, OddsCard + List;
   Group 493 and the wells' wrappers `cut`), `keep` (row thumbs stay split).
   - The full plan (17,635 chars) was stored in a hidden frame name on the temp page; `gen_plan.py` rebuilds
     `plan_raw.lua` locally and checks it against that copy's hash (match).
2. **`fix_plan.py`** → `plan_fixed.lua`: SideBtn1-3 made buttons (the planner only treats names ending in "Btn");
   text boxes given the room they have (Heading title 420 px, card title centred 330 px, counts, row texts; Chance
   right-aligned).
3. **Sheet:** 2× `download_assets` of the temp sheet → `sheet.png`; `prepare.py` → 79 pictures, 19 uploads
   (`final/`), overlay bake, round avatar clip, render-noise copies merged (`SAME`), koi crate from `raw/`.
   Served from 127.0.0.1:8847; uploaded in two batches (10 + 9).
4. **Build:** `gen_build.py InventoryScreen_Import "797:159 Inventory"` (META `Board=true`, `Center=true`) →
   `build.lua` (39,975 bytes, checksum 2280358906), run from 127.0.0.1:8847 after a checksum check.
5. **`post_build.lua`**: 51 FitLine labels lose their UITextSizeConstraint (the figma_import BigText bug).

The temporary Figma page (807:146) was removed; the Inventory group's bounds were re-read afterwards: unchanged.

## Checks

| Check | Result |
|---|---|
| `probe.lua` at 11 sizes (iPhone SE 667×375, iPhone 15, Android 20:9, iPad 4:3, iPad Air, 720p console, Steam Deck, 1080p, 21:9, 3440×1440, 4K) | every section on screen, no overlaps (none in the design either), 0.00 px section error at 1080p; 52 labels, none squeezed |
| `inner.lua` (215 parts) | worst 0.00 px vs Figma; nothing missing; every ImageLabel has an image |
| Visual 1080p | `studio_preview.jpg` (`preview.lua`: unsaved copy with the Scaler's maths); `compare.jpg` (Figma above, Studio below; Figma's group render leaves out the 4 page-level buttons) |

## Not done / notes

- **Not wired yet:** a Drafts template like the other imports. The live Inventory (`StarterGui.UI.InventoryScreen`,
  bound by `InventoryController.InventoryScreen`, see `../inventory/build/CONTRACT.md`) is untouched; making this one
  live means a new binder for this tree (Grid slots, CrateCard, OddsCard rows) and a swap like `../group367_live`.
- **SideBar** (three "+" wells and the avatar well) has no job yet; the names are placeholders.
- **Small text on phones:** row / slot texts are 20 px in the design, about 7 px on a 667×375 phone (proportional).
- `check/sim_buttons.py` needs Figma 2× renders of 803:796 and 803:865 in `check/` (temporary, not kept).
