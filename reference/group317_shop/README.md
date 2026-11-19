# Group 317 → WeaponShopScreen

On 2026-10-03, Figma "Splatoon UI" › Gameplay HUD › **"Group 317"** (node `256:146`, 1920×1080), the weapon shop, was imported into the WIP place as **`StarterGui.UI.WeaponShopScreen`**.

- It is a template ScreenGui and is left `Enabled = false`, like the other imported screens.
- It has 334 layers, which come to 754 Roblox objects once corners, outlines, shadows and gradients are counted.
- Node 256:146 used to hold the combat-text mock-up. That older import is `StarterGui.UI.CombatTextScreen` (see `../group317_export/`). It is a separate ScreenGui and was not touched.

![Figma (top) vs Studio (bottom)](compare_figma_top_studio_bottom.jpg)

## What's in it

Every Figma layer is its own Roblox object. Anything can be moved, resized, recoloured, re-texted or given a new picture in Studio.

```
WeaponShopScreen (ScreenGui)
  Scaler (LocalScript)
  Screen
    Backdrop          dark dim over the game (Figma's mock screenshot); Image empty, drop any picture in
    NetWorthPanel     left edge:   Drip1-3, Trim (pictures), Panel
      Panel           Splatter, Shine, OwnedHeader / ForSaleHeader / PremiumHeader,
                      Slot1-9, CollectTitle, CollectCounter, Bar.Fill, Outline
        SlotN         Halftone, Icon (weapon picture, Fit), [Title "?" on locked slots], Outline
                      attribute Group = Owned / ForSale / Premium
    WeaponCard        right edge:  Drip1-3, Trim (pictures), Panel
      Panel           Splatter, Shine, Title, KillsChip.Counter, Stat1-6 (Band, Label, Counter),
                      Chart (Baseline, Shot1-10 = Bar(+Gloss) + Counter, Caption, Outline),
                      EquipBtn (Drip, Face, Hover, Pressed), Outline
    Buttons           bottom:      FavoriteBtn / ContractsBtn / CharmsBtn / SkinsBtn / KillFxBtn
                                   (Splat, Icon, Pill = Shine + Title + Outline, Hover, Pressed)
    CloseBtn          top right:   Drip, Face, Icon, Hover, Pressed
    Tabs              top left:    PistolsBtn / AutomaticsBtn / ShotgunsBtn / MiscBtn
                                   (Drip, Face = [Splatter] + Shine + Title + Outline, Hover, Pressed)
```

- **Buttons** (`…Btn`) are ImageButtons. Their hidden `Hover` / `Pressed` layers appear while the button is:
  - hovered or selected with a gamepad (`Hover`)
  - pressed (`Pressed`)

  The Scaler handles this.
- **Texts.** Each text is a frame holding two TextLabels:
  - `Text`, the words you see.
  - `Shadow`, its drop-shadow copy.

  In game the Scaler copies `Text`'s words to `Shadow`. In Studio, edit both.

  Texts use TextScaled: to change the size, change the frame's height. Fonts map as follows; `FigmaFontSize` keeps the Figma size:
  - Fredoka Bold → FredokaOne at 1.155 × the Figma size.
  - Montserrat Black Italic → Montserrat Heavy Italic.
- **Pictures.** Set any ImageLabel's `Image`. The empty slots (Slot4–9) already have an empty `Icon` ImageLabel ready for a weapon picture. You can also add an ImageLabel to any frame.
- `DX` / `DY` / `DW` / `DH` attributes on each object hold its rectangle in the 1920×1080 design.

## Scaling (PC, console, mobile)

- Every Position and Size is in scale units of its parent.
- Each section (Tabs, NetWorthPanel, WeaponCard, Buttons, CloseBtn) is pinned to its nearest screen edge and keeps its shape with a `UIAspectRatioConstraint` (FitWithinMaxSize).
- Corners are UICorner scale radii.
- Outlines and shadows are measured in pixels, so the Scaler resizes them to the screen from the 1080p values. It reads these attributes:
  - UIStroke `BaseThickness`
  - UIShadow `BaseBlur`, `BaseOffset` and `BaseSpread`

  Shadow pixels are rounded and kept at least 1 px.
- `scaling_check.jpg` shows the screen at phone 19.5:9, tablet 4:3, ultrawide 21:9 and PC 16:10. Sections stay on their edges and nothing overlaps.

## How close it is to Figma

The layout, colours, gradients, outlines and text sizes match the Figma render (see the comparison above). Shadows needed three adjustments:

- **Outline included.** A Figma drop shadow is cast by the layer *with* its outline; a Roblox UIShadow ignores the UIStroke. The builder adds 2 × the outer outline width to `Spread`. Roblox's Spread is the total growth, half on each side.
- **Glow on top.** With several shadows, Roblox draws the first one on top, and Figma the last. The builder gives the last shadow ZIndex -1 and earlier ones lower values. The selected tab's lime glow now lies over its dark-green shadow, as in Figma.
- **Rounding.** UIShadow sizes are whole pixels and Roblox truncates them (2.6 → 2), so values are rounded.

Other differences:

- The Backdrop is a plain dim instead of Figma's blurred screenshot.
- **Renamed** so every path is unique and meaningful:
  - Figma's slots (it had two "Slot2"s) are numbered Slot1–9 row by row.
  - "Group 325/326/327" → `OwnedHeader` / `ForSaleHeader` / `PremiumHeader`; their dividers get `Left` / `Right`.
  - In CloseBtn, "Drip1"/"Frame" → `Drip`/`Face`, matching LoadoutScreen.
  - "StateHovered"/"StatePressed" → `Hover`/`Pressed`.

## Images

`assets.json` lists every image.

- **19 new uploads:**
  - the panel trims, drips and splatters
  - the halftone
  - the two owned-weapon icons
  - the tab and Equip drips
  - the Shotguns splatter
- **Reused uploads:**
  - The five bottom buttons use Group 332's images (`../group332_export/assets.json`).
  - CloseBtn and the Shine texture use Group 326's (`../group326_export/assets.json`).
  - Both are the same Figma components with the same bounds and signatures.

Images are white-on-transparent where Figma's are, and keep their Figma opacity as `ImageTransparency`.

## Rebuilding

1. **Extract.** Run `../figma_screens/extract.js` through use_figma with `__ROOTS__ = ['256:146']` in pages of 125 (OFFSET 0 and 125). Save the results as `g317_p1.json` and `g317_p2.json`.
2. **Images (only for new art).**
   - Clone the art nodes onto a temporary page as one transparent sheet, at opacity 1.
   - Export the sheet with download_assets (png, scale 2) as `sheet.png`, with the rects in `sheet_rects.json`.
   - Run `python3 slice_sheet.py`, then delete the temporary page.
   - Upload `layers/*.png` with `upload_image` from `python3 -m http.server 8791 --bind 127.0.0.1`.
   - Add the new IDs to `assets.json` and to `SIG` in `gen_build.py`.
3. Run `python3 gen_build.py` to write `build.lua` from `build_template.lua`. Edit those two files, not `build.lua`.
4. In Studio (Edit mode), delete the old `WeaponShopScreen`, then run `build.lua`. It refuses to overwrite an existing screen. Two ways to run it:
   - Paste it into the command bar.
   - Serve this folder on port 8791 and run `loadstring(game:GetService("HttpService"):GetAsync("http://localhost:8791/build.lua"))()` through execute_luau.

## Files

| File | What |
| --- | --- |
| `gen_build.py`, `build_template.lua` | the generator and the builder template |
| `build.lua` | generated builder (what was run on 2026-10-03) |
| `assets.json` | image IDs (new + reused) |
| `sheet.png`, `sheet_rects.json`, `slice_sheet.py`, `layers/` | the exported art sheet and its slices |
| `figma_group317_shop.png` | Figma render of the node |
| `studio_preview.jpg` | Studio render, 1919×1080, Scaler applied |
| `compare_figma_top_studio_bottom.jpg` | the two above stacked |
| `scaling_check.jpg` | phone / tablet / ultrawide / 16:10 layouts |
