# Group 315 → WIP `StarterGui.UI.LobbyScreen`

Figma "Splatoon UI" › Gameplay HUD › **Group 315** (`188:731`, the lobby HUD) plus the three side buttons
that sit over it as page-level layers: `266:4634` Loadout, `266:4688` Shop and `266:4766` Inventory.
Built 2026-10-03 in the WIP place (placeId 116196356143708). It is a separate ScreenGui in `StarterGui.UI`
and is left **disabled** like the other imported screens; set `Enabled` to show it.

```
LobbyScreen (ScreenGui, IgnoreGuiInset, DeviceSafeInsets, ZIndexBehavior Sibling)
├─ Scaler (LocalScript)       outlines / shadows follow the screen size; button hover + press overlays
└─ Screen
   ├─ SideButtons             left edge, vertically centred
   │  └─ LoadoutBtn / ShopBtn / InventoryBtn  (ImageButton)
   │     ├─ Drip1, Drip2, Frame   jelly button art (pictures)
   │     ├─ Icon                  weapon picture: change its Image
   │     ├─ Title                 Shadow + Text TextLabels
   │     └─ StateHovered / StatePressed (hidden) › Fill   shown by Scaler on hover / press
   └─ BottomPlates            bottom edge, horizontally centred
      └─ OrangePlate / LimePlate / PurplePlate  (ImageButton)
         ├─ Plate                 plate picture, holds MODES / SPAWN / PASS (Shadow + Text)
         ├─ Drip1, Drip2          pictures
         └─ Pill                  "Press F" key hint: gradient fill, outline stroke, Outline, Shine, label
```

## Editing
- Every Figma frame is an **ImageLabel / ImageButton**, so any of them can take a picture (`Image`),
  be resized or moved (scale units), recoloured (`BackgroundColor3`, `ImageColor3`) or deleted.
- Every text is a **TextLabel**. A label with a shadow is a holder Frame with a `Shadow` and a `Text`
  label, so change **both** when you edit the words. Labels are `TextScaled` in boxes one line tall and
  wider than the words, so longer text keeps the same size.
- The plates and side buttons are ImageButtons with `AutoButtonColor` off: connect `.Activated`.
- Names come from Figma. The exception is the side buttons, which are all "LoadoutBtn" in Figma; here
  they are named LoadoutBtn / ShopBtn / InventoryBtn.

## Scaling (PC, mobile, console)
- Sizes and positions are scale units of the 1920×1080 design.
- Each section keeps its shape with a `UIAspectRatioConstraint` (FitWithinMaxSize) and is pinned to its
  screen edge inside the device safe area.
- Corners are `UICorner` scale radii.
- The Scaler LocalScript rescales the pixel values from attributes authored at 1080p: `UIStroke`
  "BaseThickness", and `UIShadow` "BaseBlur" / "BaseOffset" / "BaseSpread".
- Checked in Studio at 16:9, 19.5:9, 4:3, 21:9 and 1:1 (`studio_preview.jpg`,
  `studio_layouts_phone_tablet_ultrawide_square.jpg`). `compare_plates_figma_top_studio_bottom.png`
  compares Figma (top) with Studio (bottom).

## Rebuild
1. Delete `StarterGui.UI.LobbyScreen`.
2. Run `build.lua` in the Studio command bar. It is a single undo step, and a failed run leaves nothing
   behind.
3. If `spec.json` or `build.template.lua` change, run `python3 make_build.py` first to regenerate
   `build.lua`.

## How it was made
1. **Spec.** `reference/screens_import/planner.js` produces `spec.json`. It was run with items
   `260:1856, 260:1886, 260:1901, 266:4634, 266:4688, 266:4766`, and with `EXCLUDE = 260:1901, 266:4688`
   because in Figma PurplePlate is nested inside OrangePlate's Plate and the Shop button inside the
   Loadout button's Frame. Both become their own parts here. The planner also folds Figma's
   stacked-copy text shadows (two equal texts, the lower one drawn first) into one label with a Shadow.
2. **Vector art.** `reference/screens_import/sheet.js` packed the layers Roblox can't draw onto one
   transparent sheet on a temporary page, which was then deleted. The Loadout Frame clone had the nested
   Shop button removed. The sheet was exported at 2× (`sheet_2x.png`) and cut into `layers/*.png`.
3. **Image fills** (plates, drips, icon) are the original Figma pictures from `download_assets`
   rawImages. Figma's `imageHash` is the SHA-1 of the file, so `shasum` maps each file to its fill.
   The Shine is the same file LoadoutScreen uploaded, so its asset is reused.
4. **Upload.** Files were served on `http://localhost:8795` and uploaded with upload_image. The IDs are
   in `assets.json`.
5. **Not imported:** Group 304 (`188:732`), a baseplate screenshot mock-up behind the plates.
