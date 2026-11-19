# Group 307 → `StarterGui.UI.GameplayHUDScreen` (WIP place, 2026-10-03)

Source: Figma "Splatoon UI" › Gameplay HUD › **Group 307** (node `140:3903`, 1920×1080), the in-match
HUD. The frame was redesigned after the 2026-09-30 import (`../group307_export/`, now in the "UI"
place). This is the new design, built as its own template next to the other WIP screens. The user
chose WIP. The old HUD in the UI place is untouched.

## What was built (529 objects)

```
StarterGui.UI.GameplayHUDScreen   ScreenGui, Enabled = false (like the other UI templates)
  Scaler                          LocalScript (copy of LoadoutScreen.Scaler)
  Screen
    ModeLabel                     top left: Star (image), Mode "TEAM DEATHMATCH" (left-aligned)
    Top                           top centre, one section so the timer's drip stays between the teams
      TopBar
        LimeScore / MagentaScore  Drip1, Drip2, Glow (white, tinted), Blob, Score ("15" / "12")
        Timer                     Drip, Blob, Time ("1:05")
      Roster
        LimePlayer1-5, MagentaPlayer1-5
                                  Drip, Blob, Well (native), Weapon, Dead (the X), Rank, Score
    KillFeed                      top right: Kill1, Kill2 pills (Shine, Outline, Killer, Weapon, Victim)
    Crosshair                     centre: Reticle, InkTank > Fill > Gloss, Points ("+2p", tilted 5°)
    Controls                      right: EmoteKey, SettingsKey, SlideKey, InspectKey
    Actions                       right: ReloadKey, MapKey, ScoreboardKey
                                  each key row: Label + Keycap > Key
    Loadout                       bottom left:
      SpecialBtn                  Drip1, Drip2, Glow, Blob, Icon (lightning), Hover, Pressed, Keycap "E"
      Item1Btn - Item3Btn         Drip, Blob, Well, Weapon, Hover, Pressed, Slot ("1" - "3")
      HealthBar > Fill > Gloss
```

- **Images**: only the painted art.
  - The jelly blobs, drips, weapon icons, splatted X, lightning icon, reticle, star, and the buttons'
    Hover (white 18 %) and Pressed (black 26 %) overlays.
  - 64 layers (59 unique uploads). They were cloned onto a temporary Figma page with a transparent
    background, exported as one 2× sheet, and cropped by each layer's render bounds (`layers/`,
    `layers.json`, `assets.json`).
  - Each image sits at its exact Figma position (`FigmaLayer` attribute = layer name).
- **Glows**: in Figma the lime / magenta glow is a drop shadow baked into a blob. Here it is a
  separate white blurred `Glow` image tinted with `ImageColor3`, at transparency 0.55 (0.5 on
  SpecialBtn), so it can take any team colour. The blobs themselves are greyscale and can be tinted
  the same way.
- **Native objects** (fully editable):
  - Wells, keycaps, kill-feed pills, the ink tank and the health bar.
  - Built with `UIGradient` (top → bottom, as in Figma), `UIStroke` (Outer), `UICorner` and
    `UIShadow`.
  - The kill-feed pills reuse the Shine gloss texture of LoadoutScreen / LoadoutEditScreen; it is the
    same image in Figma.
  - Drop shadows: a `UIShadow` ignores its frame's `UIStroke`, while Figma's shadow includes the
    outline. So each shadow's `Spread` is 2 × the outline width (attribute `BaseSpread`, scaled by
    the Scaler), as measured by a parallel session the same day.
- **Texts**: every text is a TextLabel with `TextScaled`.
  - Most are a `Shadow` + `Text` pair with outline and drop shadow; keycap letters are a single `Key`
    label.
  - Fredoka Bold → `FredokaOne` at 1.155 × the Figma size.
  - Kill2's names are Montserrat Black Italic → Roblox `Montserrat`, Heavy, Italic, at 1.219 ×.
- **Not imported**: the Figma background, a baseplate screenshot with a mouse cursor in it. In game
  the HUD sits over the 3D view.

## Scaling: PC, console, mobile

- **Layout**: every size and position is a scale unit of the 1920×1080 design.
  - Each section has a `UIAspectRatioConstraint` (FitWithinMaxSize) and is pinned to its own edge:
    ModeLabel top-left, Top top-centre, KillFeed top-right, Crosshair centre, Controls / Actions
    right, Loadout bottom-left.
  - `ScreenInsets = DeviceSafeInsets`, so notches and the console safe area are respected.
- **Scaler script**: scales outlines (`BaseThickness`) and shadows (`BaseBlur` / `BaseOffset`) with
  the screen. It also shows `Hover` / `Pressed` on SpecialBtn and Item1Btn - Item3Btn.
- **Checked in Studio**: every visible element's absolute rectangle was measured at 1920×1080,
  1280×720, 750×390 and 667×375 (phones inside the safe area), 1024×768, 1180×820, 2560×1080 and
  3440×1440.
  - Nothing goes off-screen at any size.
  - No element of one section touches an element of another.
- **On phones the HUD shrinks with the screen.** At 375 pt tall it is about 35 % of the design size,
  so key letters are about 10 pt. The key hints mean little without a keyboard; the game code may
  want to hide `Controls` / `Actions` on touch devices.
- **Text size cap**: `TextScaled` stops at 100 px. Only the timer gets near it, and only on screens
  taller than about 1600 px.

## Editing

- **Numbers and names**: set `Text` on both `Shadow` and `Text` of a block (e.g.
  `Top.TopBar.Timer.Time`, `Roster.LimePlayer1.Score`, `KillFeed.Kill1.Killer`).
  - Boxes are wider than their text, so values keep their size.
  - Kill-feed killers grow to the left and victims to the right.
  - Key labels grow to the left; the mode name grows to the right.
- **Bars**: `Crosshair.InkTank.Fill` grows up from the bottom, so set its `Size.Y` scale for the ink
  level (0.565 in the design). `Loadout.HealthBar.Fill.Size.X` is the health (0.3 in the design).
- **Splatted player**: hide `Weapon` and `Drip`, show `Dead`. Each roster cell has an attribute
  `Splatted`; it is just a marker, and nothing reads it yet.
- **Pictures**: swap `Weapon` / `Icon` / `Blob` / `Drip` images freely.
  - Icons use ScaleType Fit, blobs Stretch.
  - Recolour with `ImageColor3`, glows included.
- **Outline width / shadows**: edit the `BaseThickness` / `BaseBlur` / `BaseOffset` attributes. The
  Scaler applies them at runtime.
- **Layout**: move or resize anything inside its section (scale units). Move a section to move its
  whole group.
- **Viewing**: set `GameplayHUDScreen.Enabled = true` to see it in the editor. It is off so it doesn't
  show over playtests. The Scaler doesn't run in Edit mode.

## Not wired yet

This is a template like the other imports. The live in-game HUD is still the code-built one
(UIController `Hud` widgets). Nothing updates this screen and the buttons do nothing.

## Files

- `build.lua`: the builder, run once in Studio's Edit mode.
  - It copies `LoadoutScreen.Scaler` and refuses to overwrite an existing `GameplayHUDScreen`.
  - It reports any layer it didn't use; there were none.
- `layers.json`: per layer, its file, design rectangle (crop-adjusted), pixel size, sha1 and asset id.
  `assets.json`: name → asset id.
- `layers/`: the 64 cropped layers (2×, transparent). `sheet_2x.png`: the exported sheet.
  `layers_figma.json`: the sheet / design rectangles Figma reported.
- `figma_group307.png`: the Figma render (with its mock background).
- `studio_preview.jpg`: the Studio edit-mode view with the screen enabled.
