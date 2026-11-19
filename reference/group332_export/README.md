# Group 332 → `StarterGui.UI.LoadoutEditScreen` (WIP place, 2026-10-03)

Source: Figma "Splatoon UI" › Gameplay HUD › **Group 332** (node `269:6277`, 1920×1080), the
"Loadout 1" editor:

- the Primary / Secondary / Utility weapon cards, each showing "Corrupted AK-47";
- the Abilities card;
- the Favorite / Contracts / Charms / Skins / Kill FX buttons;
- the close button.

It is the screen that opens from a loadout's EDIT button on `LoadoutScreen` (Group 326,
`../group326_export/README.md`).

## What was built

```
StarterGui.UI.LoadoutEditScreen   ScreenGui, Enabled = false (like the other UI templates)
  Scaler                          LocalScript (copy of LoadoutScreen.Scaler)
  Screen
    Backdrop                      ImageLabel: dark dim, Image empty
    Header                        top centre, aspect-locked
      Title                       "Loadout 1": Shadow + Text TextLabels
    Slots                         left edge, aspect-locked
      Primary, Secondary, Utility ImageButton cards (420×160)
        Shine, Rim                card gloss and inner light outline
        WeaponName                "Corrupted AK-47": Shadow + Text, left-aligned
        Icon                      empty ImageLabel for the weapon picture (aspect-fit)
      Abilities                   ImageButton card (150×150) with Shine, Rim and an empty Icon
      PrimaryLabel ... AbilitiesLabel   the titles next to the cards: Shadow + Text
    Buttons                       bottom centre, aspect-locked
      FavoriteBtn, ContractsBtn, CharmsBtn, SkinsBtn, KillFxBtn   ImageButtons:
        Splat                     the jelly blob (image)
        Icon                      the picture: star, contract, charm, skin, kill effect (image)
        Pill                      native frame with its Label (Shadow + Text)
        Hover, Pressed            state images, hidden until the Scaler shows them
    EquipBtn                      transparent ImageButton: an empty 420×77 frame in Figma
    CloseBtn                      layered images: Drip, Face, Icon, Hover, Pressed (same assets as Group 326)
```

### Native vs. image parts

- **Native objects** (fully editable): the cards, the texts and the pills. Each card has:
  - fill (82, 82, 82) with a `UICorner`;
  - a 2.6 px dark outline: `UIStroke`, `BorderStrokePosition = Outer`;
  - the light inner `Rim`;
  - the `Shine` gloss image at 6 %;
  - a black `DropShadow` and a lime `Glow` (`UIShadow`).
- **Pill**: a dark purple `UIGradient` (top → bottom), outline, drop shadow, `Shine` at 5 % and a
  light `Rim`. Its label is Montserrat Black Italic (Roblox `Montserrat`, Heavy, Italic).
- **Images**: only the painted art.
  - Each button's `Splat`, `Icon`, `Hover` and `Pressed` layers were exported from Figma separately,
    on a transparent background at 2×.
  - The close button's layers are reused from Group 326.
  - Asset ids are in `assets.json`.
- **Texts**: Figma Fredoka Bold becomes `FredokaOne` at 1.155 × the Figma size, so it has the same
  cap height (see `../group317_export/README.md`). Every text is a `Shadow` + `Text` TextLabel pair
  with `TextScaled` and a `UIStroke` outline.

Every frame and label carries `DX/DY/DW/DH` attributes with its rectangle on the 1920×1080 design.

The Figma background (a blurred gameplay screenshot) is a mock-up, so it was rebuilt as `Backdrop`: a
70 % opaque dark ImageLabel. It is 240 px larger than the screen, so it also covers the safe-area
insets.

## Scaling: PC, console, mobile

- **Layout**: positions and sizes are scale units of the 1920×1080 design.
  - Each section (Header, Slots, Buttons, EquipBtn, CloseBtn) has a `UIAspectRatioConstraint`
    (FitWithinMaxSize), so it keeps its shape and sits on its own screen edge.
  - The ScreenGui uses `ScreenInsets = DeviceSafeInsets`, so phone notches and the console title-safe
    area don't cut anything.
- **Scaler script**: at runtime it multiplies every `UIStroke` (`BaseThickness` attribute) and
  `UIShadow` (`BaseBlur`, `BaseOffset`) by the screen scale. It also shows a button's `Hover` /
  `Pressed` layer while it is hovered or pressed; on touch screens only Pressed shows.
- **Checked in Studio**: the sections' absolute rectangles were measured at 1920×1080, 1280×720,
  750×390 and 667×375 (phones inside the safe area), 1024×768 and 1180×820 (iPad), 2560×1080 and
  3440×1440.
  - Nothing goes off-screen at any size.
  - Where the Slots box touches the Buttons box (1920×1080, 1280×720 and the phones), only the empty
    lower-right corner of Slots overlaps. The cards and titles never touch the buttons.
  - On phones the screen shrinks to about 36 % of the design. The close button is then about 38 pt.

## Editing

- **Pictures**: set the `Image` of a card's `Icon` (weapon / ability pictures) or of `Backdrop`.
  To change a button's art, replace its `Splat` / `Icon` / `Hover` / `Pressed` images.
- **Words**: change `Text` on both the `Shadow` and the `Text` label of a block.
  - `WeaponName` boxes are 392 px wide and left-aligned, so longer names fit before TextScaled shrinks
    them.
- **Text size**: resize the block (Frame). TextScaled follows its height.
- **Colours**:
  - Card fill: `BackgroundColor3` of the card.
  - Outlines: `UIStroke.Color`.
  - Lime glow: the card's `Glow` UIShadow.
  - Pill gradient: `Pill.UIGradient.Color`.
- **Outline width / shadows**: edit the `BaseThickness`, `BaseBlur` or `BaseOffset` attribute. The
  Scaler derives `Thickness` / `BlurRadius` / `Offset` from them at runtime.
  - `UIShadow` offset and blur are whole pixels (UDim offsets are integers), so 4.28 shows as 4.
- **Layout**: move or resize anything inside its section (scale units). Move a section to move its
  whole group.
- **More buttons**: duplicate a `...Btn`, move it, and widen `Buttons`.
  - Keep `Buttons.UIAspectRatioConstraint.AspectRatio` = width / height. Its children are in scale,
    so update their X scale too.
- **Viewing**: set `LoadoutEditScreen.Enabled = true` to see it in the editor. It is off so it doesn't
  show over playtests. The Scaler doesn't run in Edit mode, so strokes show their 1080p widths there.

## Not wired yet

Nothing opens or closes this screen yet, and the buttons don't do anything; it is a template like
the other imports. To use it, clone it into `PlayerGui` and connect:

- `CloseBtn.Activated`;
- each card's `Activated` (pick a weapon);
- the five bottom buttons.

## Later fix (2026-10-03): shadows

A parallel session found two `UIShadow` behaviours, and both screens were updated in Studio and in
`build.lua`:

- **Outline**: a `UIShadow` ignores the frame's `UIStroke`, while Figma's drop shadow and glow
  include the outline. Each shadow's `Spread` is now 2 × the outline width (2.568 → 5 px). It is
  stored in a `BaseSpread` attribute that the Scaler scales.
- **Order**: when a frame has several shadows, the first one created draws on top. The lime `Glow`
  now has ZIndex -1 and the black `DropShadow` -2, so the glow is on top as in Figma.

The Scaler also rounds shadow pixels now (UDim offsets are whole pixels).

## Files

- `build.lua`: the builder, run once in Studio's Edit mode. It copies `LoadoutScreen.Scaler` and
  refuses to overwrite an existing `LoadoutEditScreen`.
- `assets.json`: uploaded image ids.
- `layers/`: the 20 exported button layers (2×, transparent).
- `figma_group332.png`: the Figma render.
- `studio_preview.jpg`: the Studio edit-mode view with the screen enabled.
- `buttons_check.png`: normal / hover / pressed layer check.
