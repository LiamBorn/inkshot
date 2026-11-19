# Points-feed splash, tintable

Source: `reference/gameplay_polishing2_export/final/R1.png` (962x184, orange glossy splash).
Both outputs are 962x184 and line up 1:1 with it.

| File | What it is |
|---|---|
| `make_splash_tint.py` | Script you can rerun (`python3 make_splash_tint.py`). It reads R1.png and writes everything below next to itself. It prints the check numbers. |
| `splash_white.png` | Greyscale body. Lit body = 1.0, mid body ~0.96, deep core ~0.89-0.92, inner contour lines ~0.66, dark outline ~0.30. Alpha is the source alpha, unchanged. Under the highlights the body value is filled in from the surrounding body. Fully transparent pixels hold the nearest visible grey, never black. |
| `splash_shine.png` | Highlights only. RGB is white everywhere (transparent pixels too), and alpha is the highlight strength. Draw it untinted on top. |
| `preview.png` | Check sheet at 0.5 scale. Rows are the backgrounds: mid grey #7c8596, orange turf #e8902a and blue turf #2f5fd0. Columns are the original R1, then white+shine tinted orange (255,138,20), blue (47,111,255), lime (180,240,0) and magenta (224,43,213). |

## Roblox setup

The `ImageLabel` uses `splash_white.png` with `ImageColor3` = the victim's ink. A child `ImageLabel` named `Shine` uses `splash_shine.png`: same size and position, `ImageColor3` = white, higher ZIndex. Fade both together.

## Tint math

Every body pixel in R1 is a saturated orange/yellow (blue channel ~8) blended toward white by the highlights:

    orig = body * (1 - s) + 255 * s,   s = (B - 8) / 247

So `s` is exactly the alpha of a white layer over the body. The shine alpha is `s`, minus a 0.03 dead zone for noise. The body colour comes from un-mixing, `(orig - 255 s) / (1 - s)`. Its Rec.601 luma goes through `VALUE_CURVE` to give the grey. Where `s` > 0.22 the un-mixed colour gets noisy, so the grey blends to the surrounding body value (nearest clean body pixel, then a 2 px smoothing); it is fully replaced from `s` = 0.5. The grey under highlights averages 0.99, so there are no dark holes.

In game: `tinted = white.rgb * ink` with alpha `white.a`, then `shine` alpha-blended over it. That makes the highlight `ink * v * (1 - s) + 255 * s`, the same blend as the source art.

## Measured check

The white layer was tinted with the original's average body colour, (251.0, 128.5, 6.0), with the shine on top, then compared with R1:

- **Mean absolute RGB difference over visible pixels: 17.47 / 255.** Per channel: R 24.4, G 23.2, B 4.8. It is 16.6 on fully opaque pixels.
- For scale, a flat white layer with no shine scores 23.46. The white layer without its shine scores 22.51.
- The rest of the error is the hue shift in R1: a yellow lit rim (248,168,8) against a red-orange core (248,96,8). A single multiply turns that hue difference into a brightness difference, so it cannot reproduce it.

## Tuning

All the values are constants at the top of the script. `VALUE_CURVE` sets how dark the core, contour lines and outline go. `SHINE_DEAD` / `SHINE_GAIN` set the highlight alpha. `HL_FILL_LO` / `HL_FILL_HI` set when the body under a highlight is filled in. A darker core (0.80-0.86) gave more depth but turned the orange core brown and the lime core olive. The current curve is the result of three passes.
