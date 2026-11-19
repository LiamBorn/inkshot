# DeathScreen → `StarterGui.UI.Drafts.SplattedScreen_Deathscreen` (WIP place, 2026-10-06)

**Source:** Figma "Splatoon UI" › Gameplay HUD › **DeathScreen** (`486:474`, 1920×1080 at −3286, 5867). It is the
splatted screen redesign:
- the magenta slime border with drips;
- "SPLATTED BY" over the killer's name on a jelly splat, with the killer's avatar on the left and the respawn
  countdown with "Respawn" on the right;
- the "Hold TAB To Plan A SuperJump" pill at the bottom.

**Not imported:** the **Background** (`486:475`), the baseplate screenshot behind the design.

## Where it lives

`StarterGui.UI.Drafts`, like the other new imports.
- Its name says which live screen it could replace (the live `SplattedScreen`, Group 310).
- It is a ScreenGui with `Enabled = false`; in Studio, set `Enabled` to see it.
- The game and the tests ignore drafts. No live screen or script was touched.

## What was built

**Every GuiObject has AnchorPoint (0.5, 0.5)**: each Position is the object's centre. The builder and the post-build
step both checked it and found 0 exceptions.

```
SplattedScreen_Deathscreen      ScreenGui, Enabled = false, ScreenInsets None (the border reaches the screen edges)
  Scaler                        LocalScript (the figma_import Scaler): outlines, shadows, text past 100 px
  Screen
    Border                      the slime border: TileR0C0 … TileR2C2, 8 pictures (3 × 3, the empty centre left out)
    SplatCard                   the "splatted by" group, bottom centre
      Splat, SplatOutline       the magenta jelly splat and its light inner outline (pictures)
      KillerName                "LIAMBORN" (Shadow + Text)
      LeftGloss, BottomGloss, TopGloss, Droplet   the splat's shine and droplet (pictures)
      SplattedBy > Pill > Outline, Label           the tilted "SPLATTED BY" pill
      AvatarWell                the dark round well (gradient, outline)
        AvatarClip              round CanvasGroup: Glyph (person icon) and Avatar (empty box) are cut to the circle
      Countdown > Well          the second well: Seconds "5" (room for "10"), Avatar (empty box)
      RespawnLabel              "Respawn"
    SuperJumpHint               bottom centre
      Pill > Outline            dark capsule, HoldLabel "Hold", PlanLabel "To Plan A SuperJump"
      TabKey > Keycap > Key     "TAB"
```

- **Native and editable:**
  - the wells, the pills, the keycap;
  - all 8 texts, in FredokaOne at 1.155 × the Figma Fredoka Bold size, with outlines and a Shadow copy where Figma
    has a drop shadow.
- **Pictures (15 uploads, `assets.json`):**
  - From a 2× sheet on a temporary Figma page (since deleted): the splat, its outline, the three glosses, the droplet
    and the person icon.
  - The border, exported once at 1.5× (2880 × 1620) and cut locally into 960 × 540 tiles. Roblox images max out at
    1024 px, and one export cut locally avoids seams between tiles.
  - The SuperJump pill sits inside the border's Shine group in Figma. It was cut out of the border art and built
    natively.

## Scaling (PC, console, mobile)

- **Border:** covers the whole screen and stretches with it, like the live SplattedScreen's border. The tiles overlap
  by 1 px so no seam shows.
- **SplatCard and SuperJumpHint:** sizes and positions are scale units of the 1920×1080 design. Each keeps its shape
  with a `UIAspectRatioConstraint` and stays centred on its design spot. "Respawn" lives inside SplatCard, so it stays
  under the countdown on every screen.
- **Checked at 11 sizes** (667×375 phone to 4K; iPad, iPad Pro, 720p console, Steam Deck, ultrawide, 32:9):
  - nothing goes off-screen;
  - the card and the hint never overlap;
  - every text fits;
  - at 1080p the card is exactly where Figma has it, 836 × 273 at (622, 701).
- **Big text:** the killer's name is a 98 px line at 1080p and 196 px at 4K, where the Scaler enlarges it.
  `post_build.lua` removed the 100 px `UITextSizeConstraint` from one-line labels, which would otherwise cap that
  enlargement (the bug found during the Teleporting import).
- **Small on phones:** "TAB" is the smallest text, about 6 pt on a 667 × 375 phone, as in every proportional import.
- **Compared with Figma:** see `compare_figma_top_studio_bottom.jpg`. `studio_preview.jpg` is Studio at 1918×1080;
  the guns in it are Studio's scene.

## Editing

- **Texts:**
  - `KillerName` is a frame holding `Shadow` and `Text`; set both.
  - The others are single labels: `SplattedBy.Pill.Label`, `Countdown.Well.Seconds`, `RespawnLabel`,
    `SuperJumpHint.Pill.Outline.HoldLabel` / `PlanLabel`, `TabKey.Keycap.Key`.
- **Killer's picture:** put a headshot in `AvatarWell.AvatarClip` (e.g. set `Glyph.Image`, or give `Avatar` an
  image). Everything in there is clipped round.
- **Splat colour:** `Splat` is the magenta art; to tint it per team, a white copy would be needed, as for the HUD's
  splats.
- **Border:** swap any tile's `Image`, or hide `Border` for a cleaner screen.
- **Outline / shadow sizes:** edit the `BaseThickness`, `BaseOffset` or `BaseSpread` attributes.

## Not wired yet

This is a draft: nothing drives it. To make it the live death screen, the death-screen code
(`MatchHud/Screens/SplattedScreen`) would need to read this layout:
- the killer's name and avatar;
- the countdown;
- RESPAWN NOW / Respawn;
- the TAB key per device.

It would then be swapped in under the `SplattedScreen` name.

## Files

| File | What |
| --- | --- |
| `params.json` | planner parameters: root, skipped background and border, the pill lifted out, renames |
| `plan.lua` | the planner's 28 elements |
| `build.lua` | `figma_import/builder.lua` with this screen's META / PLAN / ASSETS. Run through HttpService + `loadstring`; it refuses to overwrite. |
| `post_build.lua` | text caps removed, round avatar clip, wider Seconds, the tiled Border |
| `sheet_2x.png`, `rects.txt`, `layers/` | the export sheet and its 7 pictures |
| `border_1_5x.png`, `border/` | the border export and its 8 tiles |
| `assets.json` | the uploads |
| `figma_deathscreen.png` | the Figma render |
| `studio_preview.jpg`, `compare_figma_top_studio_bottom.jpg` | the checks above |
