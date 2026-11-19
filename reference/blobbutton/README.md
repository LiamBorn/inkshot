# InkBlobButton — glossy blob button (UI place)

`StarterGui.InkBlobButton` in the **UI** place (placeId 73350571413956), built from `source.webp`.

## Structure

```
InkBlobButton (ScreenGui, DeviceSafeInsets, Sibling)
  BlobButton (ImageButton, scale size + UIAspectRatioConstraint 1294:1141, centred)
    Body (Frame)                       the panel and its bottom drip
      Outline / Base / Glow / Tint / Shine   (ImageLabels)
    Droplets (Frame)
      Droplet1 … Droplet5 (Frames)     each with the same five layers
    Content (Frame)                    the panel's inside, for text or icons
      Label (TextLabel, empty)         FredokaOne, white, navy UIStroke
  Scaler (LocalScript)                 scales UIStroke thickness (BaseThickness) with the button
```

Every layer is a white image, so `ImageColor3` sets its colour:

| Layer | Default colour | What it is |
|---|---|---|
| Outline | navy (1, 25, 91); droplets slightly bluer | the dark ring (full silhouette under the fill) |
| Base | (6, 66, 253) | the deep blue fill |
| Glow | (11, 252, 253) | the cyan gradient and inner rim |
| Tint | (255, 80, 253) | the lavender glow, bottom-left |
| Shine | white | the glossy highlights |

To recolour the whole button, select every layer with the same name in the Explorer (e.g. all six
`Base`) and set `ImageColor3` once. For example, an orange team uses Outline (92, 30, 0),
Base (255, 96, 10), Glow (255, 214, 40), Tint (255, 50, 120) and Shine white.

Each piece is complete on its own: the panel's ring continues where the droplets touched it, and every
droplet has its full ring. You can move, resize, hide or delete pieces freely; positions and sizes are
in scale, so the button looks the same on phone, console and PC.

## Files

| File | Purpose |
|---|---|
| `decompose.py` | splits `source.webp` into the layers (`layers/*.png`, `layers/layout.json`), writes `preview.png` (original vs rebuilt) |
| `assets.json` | uploaded image ids per layer file |
| `make_build.py` | writes `build.lua` from the layout and the ids |
| `build.lua` | the Luau that (re)builds `StarterGui.InkBlobButton` (run in the Studio command bar) |

To rebuild after changing the art:
1. Run `decompose.py`.
2. Upload `layers/*.png` and update `assets.json`.
3. Run `make_build.py`, then run `build.lua` in Studio.

The rebuilt layers match the source to a mean error of 1.5/255.
