# Figma "Settings" (577:146) → WIP `StarterGui.UI.Drafts.SettingsScreen` (2026-10-10)

## The request

> Now import this UI frame inside of WIP Place owned by Night X Liam located within Figma, under Splatoon UI, and
> under Gameplay HUD Page. Make sure a user is able to edit all the frames within the "Settings" … All the frames
> within the frame should be able to be scaled for Mobile, Console, and PC. Also make sure the anchor point is set to
> 0.5 & 0.5

The group is "Settings" (577:146, 1920×1080 at −5348, 7182 on Gameplay HUD). Its Background (577:147, a mock
baseplate screenshot) is skipped. **Page-level overlays:** the four slider rows (Group 410/411/412/413 = 578:348,
578:349, 578:362, 582:485) and the red close button (Group 393, 577:224) are page siblings laid over the group, not
its children. They're imported as part of the screen (`groups` / `extra`).

## Built

`Drafts.SettingsScreen` (Enabled = false, DeviceSafeInsets). 147 GuiObjects (90 Frames, 7 ImageButtons,
15 ImageLabels, 34 TextLabels), **every GuiObject anchored 0.5, 0.5**.

```
Screen
  Tabs                         the tab bar (top)
    ControlsBtn / CameraBtn / AudioBtn / GraphicsBtn / AccessibilityBtn     (ImageButtons)
      Face                     gradient + outline + drop shadow (CameraBtn: the lime "selected" look + glow)
        Shine (+ Splatter on CameraBtn), Bubble, Bubble2, Gloss, GlossDot, Outline
        Title                  Frame > Shadow + Text
  CloseBtn                     (ImageButton) the red jelly
    Art                        the jelly picture
    Icon                       the X (its own picture, so it can be swapped)
  Heading
    Splat                      the blue splat picture
    Label "SETTINGS"           tilted 6.6°, 104 px (FitLine: the Scaler draws it past Roblox's 100 px cap)
  List                         the rows + RESET as one section, so they stay stacked on every screen
    Row1 … Row4
      Card                     the outline frame
        Shine
        Face                   dark gradient card
          Title "Name"         left-aligned, 280 px box
          Description          left-aligned, 292 px box
        Slider
          Bar
            Track              grey gradient pill (clips)
              Fill             lime gradient (its width = the value)
                Gloss
            Knob               the handle
          Value "1.00x"
    ResetBtn                   (ImageButton) lime button, same build as CameraBtn's face
```

- **Native (recolour / resize freely):** every face, card, track, fill, knob, bubble, gloss and outline is a Frame
  with UIGradient / UIStroke / UICorner / UIShadow. Only the painted art is pictures.
- **Texts:** all FredokaOne TextLabels (Shadow + Text pairs, black outline), TextScaled.

| Picture | Asset |
|---|---|
| Tab shine (all tabs, CameraBtn too) | `rbxassetid://87463115119005` (reused: the 364 weapon shop's) |
| CameraBtn splatter | `rbxassetid://86990227349422` (reused: 364) |
| SETTINGS splat | `rbxassetid://93485648754922` (reused: 357 LOADOUTS heading splat, mean diff 0.42) |
| Close jelly (Art) | `rbxassetid://79766903910549` |
| Close X (Icon) | `rbxassetid://104126704240699` |
| Row shine (all 4 rows) | `rbxassetid://126418042173010` |
| RESET splatter | `rbxassetid://104042399231534` |
| RESET shine | `rbxassetid://78426521083436` |

## Pipeline

The figma_import kit, as in `../leaderboard_quests_export`:
1. **Plan:** `params.json` → `planner_run.js` (use_figma). Renames by id (tabs, rows, title, close), scoped names in
   the rows (Outline→Card, Slot1→Face, Group 408→Slider, Group 409→Bar, HealthBar→Track, Rectangle 9755→Knob, the
   "1.00x" Header→Value), `move` lifts the X Icon out of the jelly picture, `groups` Heading (splat + title) and List
   (rows + RESET), `extra` CloseBtn. Read in two parts (1-35 with the sheet, 36-116 in plan mode).
2. **`fix_plan.py`** (texts sized to the sample words would shrink when edited):
   - tab / RESET titles: trailing spaces dropped ("Accessibility ", "RESET "), 180 px boxes centred on the face;
   - row Title: left-aligned at its Figma left edge, 280 px (up to the slider); Description 292 px; Value 86 px.
3. **Sheet:** 2× `download_assets` of the temp sheet → `sheet.png`; `prepare.py` → 15 pictures, 8 files; 3 matched
   earlier uploads by pixel diff, 5 uploaded (`uploads.json`).
4. **Build:** `gen_build.py SettingsScreen "…"` → `build.lua` (32020 bytes, checksum 922495585), run from
   localhost:8801 with HttpService:GetAsync + loadstring after a checksum check.
5. **post_build:** FitLine labels lose their UITextSizeConstraint (34), so the 104 px SETTINGS title isn't capped
   under its BigText UIScale.

The temporary Figma page was removed. Figma bounds were re-read after the build: unchanged.

## Checks

| Check | Result |
|---|---|
| `probe.lua` at 11 sizes (667×375 phone … 4K) | all on screen, no overlaps, 0.00 px section error at 1080p; 19 labels, none squeezed |
| `inner.lua` (146 boxes) | worst 0.46 px; no missing parts; every ImageLabel has an image |
| Visual 1080p | `studio_preview.jpg` (the Scaler run on a preview copy) vs `figma_user_screenshot.webp` |
| Visual devices | `studio_devices.jpg`: phone 20:9, iPad 4:3, 720p console (half size) |

## Editable

- **Parts:** plain Frames / ImageLabels / ImageButtons / TextLabels in scale units, anchored 0.5, 0.5.
- **Slider value:** `RowN.Card.Slider.Bar.Track.Fill` width (X scale of Track) and `Knob` position (X scale of Bar);
  the text is `Value` (set both Shadow and Text).
- **Row texts:** `RowN.Card.Face.Title` / `Description` (Title is Frame > Shadow + Text).
- **Tabs:** `Tabs.<Name>Btn.Face.Title`; CameraBtn shows the selected (lime) look, the others the normal look.
- **Pictures:** swap `CloseBtn.Icon.Image`, `Heading.Splat.Image`, etc.
- **Not wired:** a Drafts template like the other imports; the game's current settings menu
  (UIController Menus/Screens/Settings) is untouched and nothing reads this screen yet.
- **Small text on phones:** Description is 20 px in the design, about 7 px on an 844×390 phone (proportional scaling).
