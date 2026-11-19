# Teleporting → `StarterGui.UI.Drafts.TeleportingScreen` (WIP place, 2026-10-06)

**Source:** Figma "Splatoon UI" › Gameplay HUD › **Teleporting**, the group `493:875` (1920×1080 at −5324, 3489). This is the Super Jump picker in the user's screenshot:
- a map title and description
- three teammate markers
- the key bar

**Two layers named "Teleporting":**
- **`482:254`** — a different Super Jump panel with a glass map card. Not imported.
- **Groups 383 (`496:1050`) and 384 (`496:1060`)** — two of the three markers. They are page-level layers laid over the frame, so they were imported with it.

**Not imported:** the **Background** (`493:876`), the baseplate screenshot behind the design.

## Where it lives

`StarterGui.UI.Drafts`, like the other new imports.
- It is a ScreenGui with `Enabled = false`. In Studio, set `Enabled` to see it.
- The game and the tests ignore drafts.
- No live screen or script was touched.

## What was built (128 objects)

**Every GuiObject has AnchorPoint (0.5, 0.5)**: each Position is the object's centre. The builder checks this and reported 0 exceptions.

```
TeleportingScreen               ScreenGui, Enabled = false
  Scaler                        LocalScript (the figma_import Scaler): outlines, shadows, big one-line text
  Screen
    MapName                     "Test Map" (Shadow + Text), tilted 7.5° as in Figma, 115 px line
    Description                 "Description"
    Marker1 / Marker2 / Marker3 the teammate markers (left, top centre, right)
      Username                  "Username"
      Keycap > Key              "1"
      Well                      the dark round well (gradient, outline)
        AvatarClip              round CanvasGroup: whatever is inside is clipped to the circle
          Avatar                the person icon (picture): set Image to a headshot
      Pin                       the stick under the well
    SuperJumpBar                bottom centre
      Pill                      dark capsule (gradient, outline)
      Keys                      white inner rim, holding the keycaps and labels
        Key1 / Key2 / Key3 / Key4 / KeyTab   keycaps (gradient, outline, coloured shadow) > Keycap > Key
        BaseLabel, ReleaseLabel "Base", "Release"
      JumpLabel                 "SuperJump to a teammate"
    Weapons                     an empty 300 × 400 area on the right, as in Figma
```

- **Native and editable:** wells, pins, keycaps, the capsule and all 20 texts. Text is FredokaOne at 1.155 × the Figma Fredoka Bold size, with UIStroke outlines and a `Shadow` copy where Figma has a drop shadow.
- **Pictures:** one upload, the person icon (`rbxassetid://81710572447076`), used by all three markers. It was exported at 2× through a sheet on a temporary Figma page, which has been deleted.

## Scaling (PC, console, mobile)

- **Layout:** sizes and positions are scale units of the 1920×1080 design. Each section keeps its shape with a `UIAspectRatioConstraint` and stays centred on its design spot. `ScreenInsets = DeviceSafeInsets`.
- **The Scaler** scales outlines and shadows (`BaseThickness`, `BaseOffset`, `BaseSpread`) with the screen. One-line texts taller than Roblox's 100 px limit are drawn at 100 px and enlarged by a `BigText` UIScale. "Test Map" uses this: its line is 115 px.
- **Checked in Studio** (`scaling_check.jpg`): phone 19.5:9, tablet 4:3, ultrawide 21:9 and PC 16:10. Nothing goes off-screen or overlaps.
- **Compared with Figma** (`compare_figma_top_studio_bottom.jpg`):
  - "Description" is within 2 px.
  - "Test Map" is 417 × 101 against 401 × 102. Figma also skews the title slightly, which Roblox can't do.
  - The bar matches.

## Two fixes on top of the generic builder (`post_build.lua`)

1. **Big text:** the builder gives every one-line label a `UITextSizeConstraint` (MaxTextSize 100).
   - Under the Scaler's BigText UIScale, that constraint also caps the *rendered* size, so "Test Map" came out about 10 % small.
   - Measured: TextBounds 367 × 100 with the constraint, 420 × 115 without it.
   - `post_build.lua` removes the constraint from one-line ("FitLine") labels. Auto-sized text below 100 px is capped by Roblox anyway.
   - `reference/figma_import/builder.lua` itself is unchanged. The session that owns it was told.
2. **Round avatar clip:** in Figma the well clips the person icon to its circle. Roblox's `ClipsDescendants` only clips to the rectangle, so each `Avatar` sits in a full-size `AvatarClip` CanvasGroup with a 0.5 `UICorner`.

## Editing

- **Texts:** a text with a drop shadow is a frame holding `Shadow` and `Text`. Set both, e.g. `MapName.Shadow` / `MapName.Text`. The others are single labels: `Description`, the markers' `Username`, the keys' `Key`, the bar labels.
- **Markers:** move a whole marker by its frame. For a player picture, set `Well.AvatarClip.Avatar.Image` (e.g. to a headshot URL). It is clipped round.
- **Outline / shadow sizes:** edit the `BaseThickness`, `BaseOffset` or `BaseSpread` attributes.

## Not wired yet

This is a draft: nothing drives it. Using it in game means:
- binding the map name, the teammates and the keys in the Super Jump code
- listing it as a screen (`Keys.UiScreens`, `ScreenPolicy`), as the live screens are

## Files

| File | What |
| --- | --- |
| `params.json` | planner parameters: root, overlaid markers, skipped background, names |
| `plan.lua` | the planner's 45 elements |
| `build.lua` | `figma_import/builder.lua` with this screen's META / PLAN / ASSETS. Run through HttpService + `loadstring`; it refuses to overwrite. |
| `post_build.lua` | the two fixes above |
| `rects.txt`, `sheet_2x.png`, `layers/` | the export sheet and the person icon |
| `assets.json` | the upload |
| `figma_teleporting.png` | the Figma render, without the page-level markers |
| `studio_preview.jpg` | Studio at 1920×1080, an unsaved copy with the Scaler's sizing applied (scripts don't run in Edit mode) |
| `compare_figma_top_studio_bottom.jpg`, `scaling_check.jpg` | the checks above |
