# Group 326 → `StarterGui.UI.LoadoutScreen` (WIP place, 2026-10-03)

Source: Figma "Splatoon UI" › Gameplay HUD › **Group 326** (node `269:5897`, 1920×1080). It is
imported together with the four slot rows that sit on top of it as separate page-level groups:
**Group 328 – 331** (`269:6189`, `269:6190`, `269:6219`, `269:6248`). The result is the loadout list:
four loadout cards with item slots, an EDIT button each, and the close button.

The EDIT screen is Group 332 → `LoadoutEditScreen` (`../group332_export/README.md`).

## What was built (370 objects)

```
StarterGui.UI.LoadoutScreen   ScreenGui, Enabled = false (like the other UI templates)
  Scaler                      LocalScript: scales outlines and shadows; shows button Hover / Pressed
  Screen
    Backdrop                  ImageLabel: dark dim (32,32,32 at 70 %), Image empty
    Loadouts                  left edge, aspect-locked
      Loadout1 … Loadout4     one row each (481×160)
        Panel                 the card (325×160)
          WideSlot1, WideSlot2   ImageButtons (140×62), each with an empty "Icon" ImageLabel
          Slot1 … Slot5          ImageButtons (50×50), each with an empty "Icon" ImageLabel
        EditBtn               ImageButton (140×62) with Label → Shadow + Text "EDIT"
    EquipBtn                  transparent ImageButton: an empty 420×77 frame in Figma
    CloseBtn                  layered images: Drip, Face, Icon, Hover, Pressed
```

- **Native objects**: every card, slot and EDIT button is built in the Figma "Face" style:
  - fill (82, 82, 82) with a `UICorner`;
  - a 2.6 px dark outline: `UIStroke` Outer;
  - a light inner `Rim`;
  - the `Shine` gloss image.
  - Panels also have a black `DropShadow` and a lime `Glow` (`UIShadow`).
- **Slot icons**: each slot's `Icon` is aspect-fit at 80 % of the slot. Set its `Image` to show an
  item.
- **Close button**: the only image art. `layers/` has its layers, exported transparent at 2×, and
  `assets.json` their ids.
- **Backdrop**: the Figma background (`figma_backdrop.png`, a blurred gameplay screenshot) is a
  mock-up, so it became the dim `Backdrop`. Drop a picture into its `Image` if wanted.

Scaling and editing work exactly as on LoadoutEditScreen (see its README): sections use scale units
plus a `UIAspectRatioConstraint`, `ScreenInsets = DeviceSafeInsets`, and the Scaler multiplies the
`BaseThickness` / `BaseBlur` / `BaseOffset` attributes by the screen scale. Every object carries
`DX/DY/DW/DH` design-rectangle attributes.

## Later fix (2026-10-03): shadows

A parallel session found two `UIShadow` behaviours, and both screens were updated in Studio and in
`build.lua`:

- **Outline**: a `UIShadow` ignores the frame's `UIStroke`, while Figma's drop shadow and glow
  include the outline. Each shadow's `Spread` is now 2 × the outline width (2.568 → 5 px). It is
  stored in a `BaseSpread` attribute that the Scaler scales.
- **Order**: when a frame has several shadows, the first one created draws on top. The lime `Glow`
  now has ZIndex -1 and the black `DropShadow` -2, so the glow is on top as in Figma.

The Scaler also rounds shadow pixels now (UDim offsets are whole pixels).

## Files

- `build.lua`: the builder, run once in Studio's Edit mode. It refuses to overwrite an existing
  LoadoutScreen.
- `assets.json`: uploaded image ids. Shine and the close-button layers are shared with Group 332.
- `layers/`: the exported close-button layers and the raw Shine texture.
- `figma_group326.png`: the Figma render. `figma_backdrop.png`: the Figma background.
- `studio_preview.jpg`: the Studio edit-mode view with the screen enabled.
- `close_layers_check.png`: close-button layer check.
