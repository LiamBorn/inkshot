# Figma "Judging" (645:1653) → WIP `StarterGui.UI.Drafts.JudgingMeterScreen` (2026-10-09)

## The request

The user resent the MVPWinner / Top5Players request text with a screenshot of the "Judging" frame selected, and
answered "Import Judging". The same rules applied: scaled for Mobile / Console / PC, editable, anchors 0.5, 0.5.

- Gameplay HUD has two layers named "Judging". This is **645:1653**: "Judging…", the 68 / 70 scores, two MAGENTA
  pills and the orange bar with the meter.
- The other one (605:146, "68.4%" / "55.3%" with Orange pills) was not imported.
- The live `StarterGui.UI.JudgingScreen` (Group 314) is untouched.

## Built

`Drafts.JudgingMeterScreen` (Enabled = false). The Figma Background (a mock screenshot) is skipped, and so are the
pills' "Shade" layers, which sat outside the clipped pills and never showed.

```
Screen
  Top
    Scores
      LeftScore  > Value "68"     FredokaOne 173 px (BigText at runtime), dark outline + drop shadow
      RightScore > Value "70"
    Title
      Label "Judging"
      Dot1, Dot2, Dot3         white circles, black 3 px outline (animate them for "Judging...")
  Bar
    ArtLeft, ArtRight          the orange bar shell in two halves (1 px overlap)
  LeftTeam  > Label "MAGENTA"   white pill (corner 72, clips), grey text
  RightTeam > Label "MAGENTA"
  Meter
    LeftMeter                  mirrored (its Fill is turned 180°)
      Fill > Art               the textured white fill (gradient + 2 textures, one at 30 %, kept as drawn)
      Marker                   the white blob marker
    RightMeter
      Fill > Art
      Marker
```

- **Parts:** 19 Frames, 6 ImageLabels, 8 TextLabels; every GuiObject anchored 0.5, 0.5.
- **Assets:**

  | Picture | Asset |
  |---|---|
  | Bar left half | `rbxassetid://78531689017840` |
  | Bar right half | `rbxassetid://72392501980925` |
  | Fill | `rbxassetid://110661312593010` (both fills) |
  | Marker | `rbxassetid://126735665620524` (both markers) |

## Pipeline

The figma_import kit, as in `../mvpwinner_export`, with these changes:

- **`params.json`:**
  - `cut` the meter groups out of the bar picture;
  - `groups` rebuilds them as Meter > LeftMeter / RightMeter, each with its Fill and Marker as separate parts;
  - the bar and the two fills are `flatten`ed. A plain image-fill export would have forced the fills' 30 % texture
    to 100 %.
- **`fix_plan.py`:** Figma's group box still counted the skipped background, so Top came out 1920 × 1080. This
  shrinks it to Scores + Title.
- **`split_bar.py`:** the bar is 1911 px at 1080p, over Roblox's 1024 px image limit, so it is cut into two halves
  (1024 × 597 each).
- **Build:** `gen_build.py JudgingMeterScreen "<figma>"` → `build.lua` (21732 bytes, checksum 1623018361).
- **After the build:** the UITextSizeConstraint (max 100) was removed from the scores' and the title's Shadow / Text
  labels. Those labels are taller than 100 px, and at runtime UiScale draws them at 100 px under a "BigText" UIScale.
  The constraint would have capped them at 100 (they came out at about 58 % size).
- **Cleanup:** the temporary Figma page was removed.

## Checks

| Check | Result |
|---|---|
| `probe.lua` at 11 sizes | all on screen, no new overlaps, 0.00 px section error at 1080p; 5 labels, none squeezed. The overlaps at 1080p are the design's own (the bar picture's transparent margins under the pills, scores and meter) |
| `inner.lua` (33 boxes) | worst 0.00 px |
| Big text (game's UiScale applied) | "68": 164 × 173 px with BigText 1.73; "Judging": 362 × 115 px |
| Visual | `compare.jpg` (Figma above, Studio below, with UiScale applied) |

## Editable

- **Parts:** plain Frames, ImageLabels and TextLabels in scale units, anchored 0.5, 0.5.
- **Meter:** a team's share is `LeftMeter.Fill` / `RightMeter.Fill` width; move the Marker to the fill's end.
- **Team names:** edit the `Label` texts. Recolour a pill with its BackgroundColor3.
- **Scores:** edit `Value` (Shadow and Text).
- **Bar art:** swap `ArtLeft` / `ArtRight`.
