# Group 324 → `StarterGui.UI.InkSplatterScreen` (WIP place, 2026-10-03)

Source: Figma "Splatoon UI" › Gameplay HUD › **Group 324** (node `266:4502`, 1920×1080 at 3464, 5876):
five white ink splats over the screen. (Not the "Group 324" inside Group 313, which is the results
screen's right team table.)

Not imported: **Group 304** (`266:4503`), the baseplate screenshot behind the splats.

## What was built

```
StarterGui.UI.InkSplatterScreen   ScreenGui, Enabled = false, ScreenInsets = None (reaches under notches)
  Scaler                          LocalScript (shared builder Scaler; nothing to scale here yet)
  Screen
    Splat1 .. Splat5              ImageLabels, back to front (Figma "image 2" .. "image 6")
```

| part | Figma layer | design rect (x, y, size) | follows |
|---|---|---|---|
| Splat1 | image 2 | 1441, 449, 479 | right edge |
| Splat2 | image 3 | 308, 96, 367 | top-left |
| Splat3 | image 4 | 0, 521, 273 | left edge |
| Splat4 | image 5 | 400, 254, 826 | bottom edge |
| Splat5 | image 6 | 913, 0, 662 | top edge |

- Each splat is the original Figma image (1254 px), resized to 1024 px, Roblox's image limit
  (`assets.json`, `pieces/`). They are pure white with soft alpha edges, so `ImageColor3` tints them
  to any ink colour, and `ImageTransparency` fades them.
- Each splat is positioned in scale of the screen and kept square by a UIAspectRatioConstraint. It
  follows the screen edge it touches in Figma, so on any screen shape the splats still reach the
  edges they reach in Figma.

## Checked (Studio, 2026-10-03)

- 1920×1080: every splat within 0.05 px of its Figma rectangle.
- Phone 844×390, iPad 1180×820, ultrawide 2560×1080, 4K 3840×2160: all five stay square, scale with
  the screen (0.361 / 0.615 / 1 / 2), keep touching their edges and stay on screen.

## Files

- `raw/`: the image fills from Figma (raw_4/5/6/8/9 are the 1254 px originals; matched to the
  fills by SHA-1, which is Figma's imageHash). `figma_splats_only.png`: Figma render of Group 333.
- `build.lua`: `../figma_import/builder.lua` with this screen's plan filled in. It refuses to
  overwrite an existing InkSplatterScreen.
