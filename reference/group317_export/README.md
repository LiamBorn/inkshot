# Group 317 → `StarterGui.UI.CombatTextScreen` (WIP place, 2026-10-02)

> **Later the same day:** the template was wired into gameplay as combat text
> (`reference/combattext/CHANGES.md`), then that was **undone at the user's request**. The template is
> back exactly as described below: white → #999999 gradients, "+150p", and the popup at y 315.
>
> One thing learned on the way: in game, the popup's spot at y 315 sits on the HUD's kill feed, which
> runs from about y 300 to 540 on the right.

Source: Figma "Splatoon UI" › Gameplay HUD › **Group 317** (node `256:146`, 1920×1080). It is the
hit text "30" / "Crit!" / "Kill!" climbing to the right, plus the points popup "LiamBorn +150p".

There is a second, unrelated "Group 317" (node `215:152`): a 125 px icon inside Group 315. It was not
imported.

## What was built

Every text is its own TextLabel; none of them is a baked image.

```
StarterGui.UI.CombatTextScreen   ScreenGui, Enabled = false (like the other UI templates)
  Scaler                         LocalScript (copy of JudgingScreen.Scaler): scales each UIStroke from BaseThickness
  Screen                         Frame, full screen
    HitText                      Frame, aspect-locked section around the screen centre
      Damage      "30"
      Crit        "Crit!"        rotated 5° counter-clockwise (Rotation -5)
      Kill        "Kill!"        rotated 5° clockwise (Rotation 5)
    PointsPopup                  Frame, aspect-locked section on the right edge
      PlayerName  "LiamBorn"     right-aligned: longer names grow to the left
      Points      "+150p"        left-aligned, starts 20 px after the name box
```

Each label has:

- `FredokaOne`, white, `TextScaled`
- a `UITextSizeConstraint` (max 100)
- a black `UIStroke` with the `BaseThickness` attribute set to 4
- a `UIGradient`, white → `#999999` top to bottom (Rotation 90), except on PlayerName, which is plain
  white as in Figma

Frames and labels carry `DX/DY/DW/DH` attributes with their design rectangle on the 1920×1080 frame.

The Figma background (the baseplate screenshot and its grey border) is a mock-up and was not imported.

## Editing

- **Words**: change `Text`, in Studio or from code (`label.Text = "1234"`). The size stays the same:
  each box is wider than its text, and TextScaled only shrinks text that outgrows its box. Tested
  with "1234", "Double Kill!" and "+1500p", which all stayed at full size.
  - A 19-character name shrank from 74 to 62 px, because PlayerName's box is 600 px wide.
  - Names up to about 17 characters stay full size. Widen `PlayerName` (to the left) for more.
- **Text size**: change the label's height. TextScaled ignores `TextSize`.
- **Outline**: edit the UIStroke's `BaseThickness` attribute. At runtime the Scaler sets `Thickness` to
  BaseThickness × screen scale.
- **Gradient**: edit the label's `UIGradient.Color`. To make a label plain, delete its UIGradient.
- **Position**: move the labels inside their section. To move a whole group, move `HitText` or
  `PointsPopup`.
- **Viewing**: set `CombatTextScreen.Enabled = true` to see it in the editor. It is off, so it doesn't
  show over playtests.

## Font matching (measured)

- **Same metrics**: Studio's `FredokaOne-Regular.ttf` and Figma's Fredoka Bold (`Fredoka.ttf`,
  wght 700) have the same ascent/descent (974/236 per 1000 em).
- **What TextSize means**: in Roblox, TextSize is the line height, 1.21 em.
- **Size difference**: at the same em, FredokaOne is ~6 % wider and its capitals ~5 % taller.
- **Result**: Figma's 65 px text matches a 75 px Roblox line. That gives the same cap height, and widths
  within 1–3 px (75/130/108/283/164 vs Figma 74/130/109/282/161).

## Gotcha

Setting `TextWrapped = false` on a label switches `TextScaled` off. The first build did that and
rendered 8 px text. `build.lua` now only sets `TextScaled = true`, which also turns wrapping on.

## Files

- `build.lua`: the builder, run once in Studio's Edit mode. It refuses to overwrite an existing
  CombatTextScreen.
- `figma_group317.png`: the Figma render.
- `studio_preview.jpg`: the Studio edit-mode view with the screen enabled.
- `compare_figma_top_studio_bottom.png`: crops comparing Figma (top) with Studio (bottom).
