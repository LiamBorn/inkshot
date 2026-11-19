# Gameplay Polishing → `StarterGui.UI.Drafts.GameplayPolishingScreen` (WIP place, 2026-10-06)

Source: Figma "Splatoon UI" › Gameplay HUD › **Gameplay Polishing** (node `475:3263`, 1920×1080 at −3286, 4621).
These are the HUD's extra pieces: the kill banner, the countdown, the special prompt, the enemy health bar, the
minimap card and the incoming-shot arrow.

The "1 Minute Left!" call-out is **Group 382** (`486:470`). It is a page-level layer laid over the frame, not a
child of it, but it is part of the design in the screenshot, so it was imported too.

Not imported: **Background** (`475:3264`), the baseplate screenshot behind the HUD.

## Where it lives

In **`StarterGui.UI.Drafts`**, like the other new imports.
- The game and the tests ignore drafts.
- In Studio it is a normal ScreenGui; set `Enabled` to see it.
- No live screen or script is touched.

## What was built (89 objects)

**Every GuiObject has AnchorPoint (0.5, 0.5)** (user request): each Position is the object's centre. The
builder checks this and reported 0 exceptions.

```
GameplayPolishingScreen         ScreenGui, Enabled = false
  Scaler                        LocalScript (copy of ResultsScreen.Scaler): outlines, shadows, the 100 px
                                countdown (FitLine), button hover / pressed layers
  Screen
    KillBanner                  top centre
      Slash                     the green jelly (picture)
      Title                     "Double Splat" (Shadow + Text), tilted 4.5° as in Figma
    Countdown                   centre
      Ring                      the soft glowing ring (picture: Roblox can't blur a stroke)
      Number                    "10" (Shadow + Text)
    Callout                     right of the countdown (Figma Group 382)
      Pill > Rim                dark capsule, outline, white inner rim
      Label                     "1 Minute Left!" (Shadow + Text)
    SpecialPrompt               bottom centre
      Pill > Outline            dark capsule
      Label                     "Special Ability! Press F"
    EnemyHealthbar              bottom left
      Bar > Fill > Gloss        dark bar, lime fill (30 % as designed), gloss, drop shadow
    Minimap                     bottom left
      Card                      the bezel and glass rim (picture)
      MapScreen                 the screen (picture): replace its Image with the map
      Gloss                     the streaks on top of the screen (picture)
      Pill > Outline, Label     "MAP"
      Keycap > Key              "TAB"
    IncomingShot                centre, under the crosshair
      Indicator                 the pink arrow (picture)
    Weapons                     right: an empty 300 × 400 area, as in Figma
```

- **Pictures**: 6 uploads (`assets.json`), exported from Figma through a 2× sheet on a temporary page that
  has since been deleted.
  - The jelly slash, without its text.
  - The ring, with its blur.
  - The minimap card in three layers (bezel / rim, screen, gloss), so a map image can sit on the screen
    under the gloss.
  - The arrow.
- **Native, editable**:
  - The three pills (gradient, outline, rim), the health bar (gradient fill, gloss, shadow) and the keycap
    (gradient, outline, coloured shadow).
  - All 6 texts: FredokaOne at 1.155 × the Figma "Fredoka Bold" size, with UIStroke outlines and a `Shadow`
    copy where Figma has a drop shadow.
- **Shadows**: each `UIShadow` grows by its outline (`Spread` = 2 × the outline width).

## Scaling: PC, console, mobile

- **Layout**: sizes and positions are scale units of the 1920×1080 design.
  - Each section keeps its shape with a `UIAspectRatioConstraint` (FitWithinMaxSize) and stays centred on its
    design spot.
  - `ScreenInsets = DeviceSafeInsets`.
- **The 100 px countdown**: Roblox draws text at most 100 px tall, and "10" needs a 115 px line. The Scaler
  draws it at 100 px and enlarges it with a `BigText` UIScale (FitLine), as the game's UiScale does for live
  screens.
- **Checked in Studio**: a copy of `Screen` was laid out in boxes of each size.
  - Sizes: iPhone SE 667×375, iPhone 15 safe area 734×372, 20:9, iPad 4:3, iPad Pro, console 1280×720,
    Steam Deck 16:10, 1920×1080, 3440×1440, 5120×1440 and 3840×2160.
  - Nothing goes off-screen and no section overlaps another.
- **Small on phones**: the smallest text, the "TAB" key, is about 10 pt on a 375 pt tall phone.

## Editing

- **Texts**: set `Text` on both `Shadow` and `Text` of a block, e.g. `KillBanner.Title` or `Countdown.Number`.
  The pill labels and the key are single labels.
- **The health bar**, fraction `f`: `Fill.Size = UDim2.fromScale(f, 1)` and `Fill.Position = UDim2.fromScale(f / 2, 0.5)`
  (centre anchor).
- **Pictures**: swap any `Image`, e.g. `Minimap.MapScreen` for the map.
- **Tilt**: `KillBanner.Title.Rotation`.
- **Outline width / shadows**: edit the `BaseThickness`, `BaseOffset` or `BaseSpread` attributes.
- **Layout**: move or resize anything inside its section. Move a section to move its whole group.

## Not wired yet

This is a draft: nothing drives it.
- The live HUD already has call-outs ("1 MINUTE LEFT!" in its ToastSlot), a minimap screen and a special
  prompt of its own.
- Using these designs in game means hooking them into the HUD code (MatchHud / GameplayScreen).

## Files

- `build.lua`: the builder. It was run in Studio through HttpService + `loadstring`; the checksum was
  checked first. It refuses to overwrite an existing draft and reports any anchor that isn't 0.5, 0.5.
- `layers.json` (rects, sha1, assets), `assets.json`, `layers/` (the 6 pictures).
- `sheet_2x.png`, `sheet2_2x.png`: the export sheets. The second re-exports the slash without its text,
  which sat one level deeper than the first strip looked.
- `figma_gameplay_polishing.png`: the Figma render. It doesn't include the page-level "1 Minute Left!" layer.
- `studio_preview.jpg`: Studio at 1920×1080. That shot is an unsaved copy with the Scaler's sizing applied,
  because scripts don't run in Edit mode.
