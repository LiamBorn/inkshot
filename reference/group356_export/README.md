# Group 356 → `StarterGui.UI.Drafts.GameplayHUDScreen_Group356` (WIP place, 2026-10-05)

Source: Figma "Splatoon UI" › Gameplay HUD › **Group 356** (node `377:1386`, 1920×1080 at −1153, 4628),
the "FIRST TO 200!" Team Deathmatch HUD with splat-shaped scores. Not imported: **Background**
(`377:149`), the baseplate screenshot behind the HUD.

## Where it lives

In **`StarterGui.UI.Drafts`**, like the other new imports. `StarterGui.UI` itself holds the 12
registered screens that the game binds and the UI specs count (see `../group353_export/README.md`).
A draft breaks nothing: the game and tests ignore it, and at boot its Scaler is stripped. In Studio
it is a normal ScreenGui; set `Enabled` to see it. The live `GameplayHUDScreen` (Group 353) is
untouched.

## What was built (435 objects)

**Every GuiObject has AnchorPoint (0.5, 0.5)** (user request): each Position is the object's centre,
so parts scale and tween around their middle. The builder checks this and reported 0 exceptions.

```
GameplayHUDScreen_Group356     ScreenGui, Enabled = false
  Scaler                       LocalScript (copy of LoadoutScreen.Scaler): outlines, shadows
  Screen
    Top                        top centre
      TopBar
        GoalLabel              "FIRST TO 200!" (grows to the left)
        LimeScore              Splat (picture), Droplet1-4 (pictures), Score "19"
        Timer                  Splat (picture), Time "3:05"
        MagentaScore           Splat (picture), Droplet1-4 (pictures), Score "19"
        ModeLabel              "TEAM DEATHMATCH" (grows to the right)
      Roster
        Player1 - Player9      attribute Team = Lime / Magenta
          Splat                the jelly splat with its droplets (picture)
          Well > Mask > Avatar dark socket; Mask is a round CanvasGroup, so any Avatar picture is
                               clipped to the circle (e.g. a Roblox headshot)
          Rank, Score          "#1" / "#2" …, "31"
    Killstreak                 left: Bar > Fill > Gloss (orange), Label "Ready (F)"
    Crosshair                  centre of the screen: Reticle (picture), InkTank > Fill > Gloss,
                               Points > Label "+2p" (yellow → orange UIGradient)
    Weapons                    right: Controls (EmoteKey / SettingsKey / SlideKey / InspectKey),
                               Weapon1Btn - Weapon3Btn (ImageButtons: Weapon picture, Keycap 1-3)
    Shortcuts                  bottom right: ScoreboardKey (TAB), QuickMeleeKey (F)
    HealthBar                  bottom left, the bar itself: Fill > Gloss (lime)
```

- **Pictures**: only the painted art, as 10 uploads (`assets.json`).
  - The three score / timer splats, a lime and a magenta droplet, a lime and a pink roster splat
    (the 9 cells use these two), the avatar, the reticle and the blaster icon.
  - The 33 exported layers were cloned onto a temporary transparent Figma page, exported as one 2×
    sheet and cropped by each layer's render bounds (`layers/`, `layers.json`).
  - Exact and near-identical crops (mean pixel difference < 0.2) share one upload. Each part still
    has its own ImageLabel, so any one can be swapped.
- **Native, editable**:
  - Keycaps: white → lilac gradient, outline, lilac drop shadow.
  - Wells: dark gradient circle.
  - Health, killstreak and ink bars: UIGradient fills, outline, rounded ends, gloss strip, drop
    shadow.
  - All 40 texts: TextLabels in `FredokaOne` at 1.155 × the Figma size, with outline (UIStroke) and
    a `Shadow` copy.
- **Shadows**: each `UIShadow` grows by its outline (`Spread` = 2 × the outline width), because a
  UIShadow ignores its frame's UIStroke while Figma's shadow includes it.
- **The splats are coloured art** (lime / magenta / grey with textures), so `ImageColor3` can only
  darken them, not recolour them. To make a cell the other team, set its `Splat.Image` to the other
  roster splat's id. Both ids are in `assets.json`: `Player1Splat` is lime, `Player3Splat` is pink.

## Scaling: PC, console, mobile

- **Layout**: sizes and positions are scale units of the 1920×1080 design.
  - Each section (Top, Killstreak, Crosshair, Weapons, Shortcuts, HealthBar) keeps its shape with a
    `UIAspectRatioConstraint` (FitWithinMaxSize).
  - With centre anchors, a section stays centred on its design spot. On screens that aren't 16:9 it
    shrinks toward that centre, so edge sections sit a little in from the edge rather than flush.
  - `ScreenInsets = DeviceSafeInsets`.
- **Scaler script**: scales outlines and shadows (`BaseThickness`, `BaseBlur` / `BaseOffset` /
  `BaseSpread`) with the screen.
- **Checked in Studio** at 1920×1080, 1280×720, 750×390 and 667×375 (phones inside the safe area),
  1024×768, 1180×820, 1080×1080, 2560×1080 and 3840×2160.
  - Nothing goes off-screen.
  - No element of one section touches another section.
  - All anchors are 0.5, 0.5.
- **Small on phones**: at 375 pt tall the smallest texts (ranks, key letters) are about 9–10 pt.

## Editing

- **Texts**: set `Text` on both `Shadow` and `Text` of a block, e.g. `Top.TopBar.Timer.Time` or
  `Top.Roster.Player3.Score`. Key letters are a single `Key` label in each `Keycap`. Boxes are wider
  than their text, so values keep their size.
- **Bars** (centre-anchored): set a Fill's size and its centre together.
  - **Health**, fraction `f` (Figma: 0.3): `Fill.Size = UDim2.fromScale(f, 1)` and
    `Fill.Position = UDim2.fromScale(f / 2, 0.5)`.
  - **Ink and killstreak** fill from the bottom: `Fill.Size = UDim2.fromScale(1, f)` and
    `Fill.Position = UDim2.fromScale(0.5, 1 - f / 2)`. Figma: ink 0.70, killstreak 0.34.
- **Pictures**: swap any `Image`. The avatar is clipped round by its Mask.
- **Outline width / shadows**: edit the `BaseThickness`, `BaseOffset` or `BaseSpread` attributes;
  the Scaler applies them at runtime.
- **Layout**: move or resize anything inside its section. Move a section to move its whole group.

## Not wired yet

This is a draft template. Nothing updates it and the weapon buttons do nothing. To make it the
live HUD, follow "To replace a live screen" in the import notes: keep the `GameplayHUDScreen`
name, match the part contract the HUD code reads (CHANGES.md of Group 353), and update
Keys/ScreenPolicy/specs.

## Files

- `build.lua`: the builder.
  - It was run in Studio by fetching it from a local `python3 -m http.server` with
    `HttpService:GetAsync` + `loadstring`; the checksum was checked first.
  - It refuses to overwrite an existing draft and reports any anchor that isn't 0.5, 0.5 and any
    unused layer (none).
- `layers_figma.json`: the sheet / design rectangles Figma reported.
- `layers.json`: per layer, its file, design rectangle, sha1, and which upload it uses.
- `assets.json`: the 10 asset ids.
- `layers/`, `sheet_2x.png`: the exported art.
- `figma_group356.png`: the Figma render. `studio_preview.jpg`: the Studio edit-mode view with the
  screen enabled.
- **Figma changed during the import**: the "FIRST TO 200!" frame moved from x 271 to 305 while this
  was being built. The draft and `build.lua` follow the new position. Re-read the node before
  rebuilding.
