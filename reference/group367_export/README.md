# Group 367 → `StarterGui.UI.Drafts.LobbyScreen_Group367` (WIP place, 2026-10-05)

> **Later the same day this draft became the live `StarterGui.UI.LobbyScreen`** (the old lobby is
> `Drafts.LobbyScreen_Group315`). Changes, binder and tests: `../group367_live/CHANGES.md`. The notes below
> describe the import itself.

Source: Figma "Splatoon UI" › Gameplay HUD › **Group 367** (node `418:2113`, 1920×1080 at −1153, 9584).
This is the lobby redesign. Three groups sit over it on the page. They are page-level siblings, not
children of Group 367, but they are part of the design in the screenshot, so they were imported too:

- Group 369 (`418:2897`): the orange **GAMEMODES** plate and its "Press F" pill.
- Group 370 (`418:2933`): the purple **PASS** plate and its pill.
- Group 372 (`432:3085`): **SPAWN**'s "Press F" pill.

Not imported: **Background** (`418:2114`), the baseplate screenshot behind the lobby.

## Where it lives

In **`StarterGui.UI.Drafts`**, like the other new imports.
- The game and the tests ignore drafts; the client copy has no drafts at all (checked during a playtest).
- In Studio it is a normal ScreenGui; set `Enabled` to see it.
- The live `LobbyScreen` is untouched.

## What was built (160 objects)

**Every GuiObject has AnchorPoint (0.5, 0.5)** (user request). Each Position is the object's centre, so
parts scale and tween around their middle. The builder checks this and reported 0 exceptions.

```
LobbyScreen_Group367            ScreenGui, Enabled = false
  Scaler                        LocalScript (copy of LoadoutScreen.Scaler): outlines, shadows
  Screen
    SideButtons                 left edge
      LoadoutBtn / ShopBtn / InventoryBtn       ImageButtons
        Blob                    the jelly button with its bubbles (picture)
        Pill > Outline, Title   dark label pill: "Loadout" / "Shop" / "Inventory"
        Icon                    blaster / shop / backpack (picture)
    Currency                    bottom left
      Gems / Coins
        Bar > Outline           dark capsule, drop shadow, cyan / gold inner rim
        Counter                 "21,966" / "2,229,879" (Shadow + Text; grows to the right)
        Icon                    gem / coin (picture)
        AddBtn                  ImageButton: cyan / gold gradient, coloured drop shadow,
                                Shine, Outline, Icon (the + picture)
    BottomPlates                bottom centre
      OrangePlate / LimePlate / PurplePlate     ImageButtons
        Plate                   the jelly plate with its bubbles (picture)
        Title                   "GAMEMODES" / "SPAWN" / "PASS" (Shadow + Text)
        Pill > Outline, PressF  "Press F"
```

- **Names**: they follow the live `LobbyScreen` wherever the live code reads a name:
  - `Screen.SideButtons.LoadoutBtn / ShopBtn / InventoryBtn`
  - `Screen.BottomPlates.OrangePlate / LimePlate / PurplePlate`
  - each plate's `Plate`, and `Pill.PressF`
- **Pictures**: only the painted art, as 12 uploads (`assets.json`):
  - the six jelly shapes (three buttons, three plates), with text, pills and icons removed;
  - the three side icons;
  - the gem and the coin;
  - the + glyph.

  The two + glyphs were identical crops, so they share one upload. Each part still has its own
  ImageLabel, so any one can be swapped. The + buttons' `Shine` reuses the loadout screens' gloss
  texture (Figma image `3fc62a…`, `rbxassetid://98182048205516`) at 12 %.
- **Native, editable**:
  - Pills: dark gradient, outline, faint white inner rim.
  - Currency bars: dark gradient, outline, coloured inner rim, drop shadow.
  - + buttons: gradient, outline, coloured drop shadow, rim.
  - All 11 texts: TextLabels in `FredokaOne` at 1.155 × the Figma "Fredoka Bold" size, with a UIStroke
    outline. Where Figma has a drop shadow, a `Shadow` copy sits 2 px lower: counters and plate
    titles.
- **Shadows**: each `UIShadow` grows by its outline (`Spread` = 2 × the outline width). A UIShadow
  ignores its frame's UIStroke, but Figma's shadow includes it.
- **Figma changed since the art export**: GAMEMODES and PASS went from 35 to 40 px, with a 4 px
  outline. The draft uses the new values, which match SPAWN's outline. Re-read the nodes before
  rebuilding.

## Scaling: PC, console, mobile

- **Layout**: sizes and positions are scale units of the 1920×1080 design.
  - Each section (SideButtons, Currency, BottomPlates) keeps its shape with a
    `UIAspectRatioConstraint` (FitWithinMaxSize). It stays centred on its design spot.
  - On screens that aren't 16:9, a section shrinks toward its centre, so edge sections sit a little
    in from the edge.
  - `ScreenInsets = DeviceSafeInsets`.
- **Scaler script**: scales outlines and shadows (`BaseThickness`, `BaseBlur` / `BaseOffset` /
  `BaseSpread`) with the screen. It also shows `Hover` / `Pressed` children of a button, if you add
  some.
- **Checked in Studio**: a copy of `Screen` was laid out in boxes of each size.

  | Screen | Scale | Side → currency gap | Currency → plates gap | Pill text | Plate title |
  |---|---|---|---|---|---|
  | iPhone SE 667×375 | 0.35 | 21 | 14 | 8 | 16 |
  | iPhone 15, safe area 734×372 | 0.34 | 21 | 43 | 7 | 15 |
  | iPad 1024×768 (4:3) | 0.53 | 105 | 21 | 12 | 24 |
  | iPad Pro 1194×834 | 0.62 | 99 | 25 | 14 | 28 |
  | Console 1280×720 | 0.67 | 40 | 27 | 15 | 30 |
  | Steam Deck 1280×800 (16:10) | 0.67 | 70 | 27 | 15 | 30 |
  | PC 1920×1080 | 1.00 | 60 | 40 | 23 | 46 |
  | 20:9 2400×1080 | 1.00 | 60 | 232 | 23 | 46 |
  | Ultrawide 3440×1440 | 1.33 | 80 | 405 | 30 | 61 |
  | Super-ultrawide 5120×1440 | 1.33 | 80 | 1077 | 30 | 61 |
  | 4K 3840×2160 | 2.00 | 121 | 80 | 46 | 92 |

  At every size nothing goes off-screen and no section overlaps another. Gaps and text heights are in
  px (points on phones).
- **Small on phones**: on a 375 pt tall phone the pill labels ("Loadout", "Press F") are about 7–8 pt
  tall. That is the design scaled down as it is. If they should be bigger on touch, the quickest fix
  is a `UIScale` on `SideButtons` / `BottomPlates` for touch devices.

## Editing

- **Texts**:
  - For a counter or plate title, set `Text` on both `Shadow` and `Text`, e.g.
    `Currency.Coins.Counter` or `BottomPlates.LimePlate.Title`.
  - Pill labels are single labels: `Pill.Title` on the side buttons, `Pill.PressF` on the plates.
  - Boxes are wider than their text, so values keep their size. Counters are left-aligned after the
    icon.
- **Pictures**: swap any `Image`.
  - The jelly art is coloured, not white. `ImageColor3` can only darken it, so a new colour needs
    new art.
  - The buttons themselves (`LoadoutBtn`, `OrangePlate`, `AddBtn`…) have no image of their own. You
    can set one, or add `Hover` / `Pressed` layers.
- **Outline width / shadows**: edit the `BaseThickness`, `BaseOffset` or `BaseSpread` attributes; the
  Scaler applies them.
- **Layout**: move or resize anything inside its section. Move a section to move its whole group.

## Not wired yet (done later: see `../group367_live/CHANGES.md`)

As imported, this was a draft template: nothing updated it and its buttons did nothing. Making it the live lobby meant
swapping it in as `StarterGui.UI.LobbyScreen` and adjusting the LobbyController's `LobbyScreen` binder,
which was written for the older lobby (Group 315):
- **Titles**: the binder adds a "SPAWN" title on the lime plate at runtime. Group 367 already has one,
  so that addition (or the designer title) must go.
- **Hidden plates**: it hides OrangePlate (Modes) and PurplePlate (Pass), because those screens don't
  exist yet. The orange plate shows as VOTE during a map vote.
- **Side-button labels**: the live side buttons have their labels straight on the button (`Title` /
  `TitleShadow`) and white `Drip1` / `Drip2` that the binder paints. Group 367's labels are in pills
  and its bubbles are part of the art.
- **Currency**: the binder has no currency counters, so they need new bindings.

## Files

- `build.lua`: the builder.
  - It was run in Studio by fetching it from a local `python3 -m http.server` with
    `HttpService:GetAsync` + `loadstring`; the checksum was checked first.
  - It refuses to overwrite an existing draft and reports any anchor that isn't 0.5, 0.5.
- `layers_figma.json`: the sheet / design rectangles Figma reported.
- `layers.json`: per layer, its file, design rectangle, sha1 and upload.
- `assets.json`: the asset ids.
- `layers/`, `sheet_2x.png`: the exported art.
- `figma_group367.png`: the Figma render of Group 367 alone (the overlays aren't in it).
- `figma_group367_with_overlays.png`: the same, with GAMEMODES, PASS and SPAWN's pill composited in.
  Their exports had a grey page background, which was keyed out, so their edges have a faint dark
  fringe.
- `studio_preview.jpg`: the Studio edit-mode view with the screen enabled.
