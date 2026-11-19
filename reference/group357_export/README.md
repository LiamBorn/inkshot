# Group 357 → `StarterGui.UI.Drafts.LoadoutScreen_Group357` (WIP place, 2026-10-05)

> **Update, same day:** this import is now the live loadout screen, `StarterGui.UI.LoadoutScreen`.
> The Group 326 screen it replaced is in `StarterGui.UI.Drafts.LoadoutScreen_Group326`.
> - `Header` was renamed `Heading`, and every card and EDIT button got `DropShadow`, `Glow` and
>   `Outline`.
> - What the screen does in game, the code changes and the checks are in
>   [../group357_live/CHANGES.md](../group357_live/CHANGES.md).
> - The sections below describe the import as first built.

Source: Figma "Splatoon UI" › Gameplay HUD › **Group 357** (node `377:1986`, 1920×1080 at −1153, 5867),
the LOADOUTS screen: title splat, gem / coin bars, four loadout cards with EDIT buttons, page
navigation, a big weapon render, the emote wheel and a BACK button.

Not imported: **Background** (`377:1987`), the baseplate screenshot behind the screen. Nothing else
on the page is laid over the group.

## Where it lives

In **`StarterGui.UI.Drafts`**, like the other new imports.
- The game and the tests only bind the 12 screens directly in `StarterGui.UI`, so a draft breaks
  nothing. Drafts don't reach the client.
- In Studio it is a normal ScreenGui; set `Enabled` to see it.
- The live `LoadoutScreen` (Group 326) is untouched.

## What was built (221 objects)

**Every GuiObject has AnchorPoint (0.5, 0.5)** (user request). Each Position is the object's centre,
so parts scale and tween around their middle. The builder checked it: 0 exceptions.

```
LoadoutScreen_Group357           ScreenGui, Enabled = false
  Scaler                         LocalScript: outlines, shadows, text over 100 px, button Hover/Pressed
  Screen
    Header                       top left: Splat (picture), Title "LOADOUTS" (tilted 6.6°)
    Currency                     top right
      Gems / Coins               Bar > Outline, Counter "21,966" / "2,228,879" (grows right),
                                 Icon (picture), AddBtn (ImageButton: Shine, Icon "+", Outline)
    Loadouts                     left
      Loadout1Btn - Loadout4Btn  ImageButtons: Halftone, Splatter, Shine (texture pictures),
                                 Number "1"-"4", Primary / Secondary (Shine, Render, Outline),
                                 Ability1-3 (Icon, Outline), Passive1-2 (Icon, Outline), Outline
                                 (card 2 is the selected style: blue, glow, light outline)
      Edit1Btn - Edit4Btn        ImageButtons: Shine, Title "EDIT", Outline (Edit2 = selected, blue)
      PageNav                    PrevBtn (↓), Counter "PAGE 1/2", NextBtn (↑)
    Render                       centre: the weapon picture (600×600, tilted 6°)
    EmoteWheel                   bottom right: Body, Rim, Droplet4, Swirls (pictures), Dial,
                                 Emote1Btn - Emote6Btn (ImageButtons: Icon, Outline), Hub > Keycap > Key "B"
    BackBtn                      bottom left: ImageButton with Art (the red jelly) and Title "BACK"
```

- **Texts**: the 14 Figma texts are TextLabels in `FredokaOne` at 1.155 × the Figma "Fredoka Bold"
  size, with the dark outline (UIStroke). Every text with a Figma drop shadow (13 of them) is a Frame
  holding `Shadow` (2 px lower) and `Text`; the keycap's "B" is a single label. "LOADOUTS" is 104 px: Studio's edit view shows it at the 100 px text limit, and the
  Scaler restores its size in game.
- **Native, editable**: card / slot / button / bar / dial / hub / keycap bodies are Frames or
  ImageButtons with the Figma gradient (UIGradient), outline (UIStroke), corners (UICorner) and
  drop shadows / glows (UIShadow; `Spread` includes the outline, as Figma's shadows do).
- **Pictures**: only the painted art. 75 image layers use 26 images:
  - 24 new uploads (`assets.json`): card halftone / splatter / shine textures, the shine of slots,
    EDIT, page and + buttons, the two weapon renders (slot size) and the big render, the three
    ability icons and the empty-passive ⊘, the page arrows, the + glyph, the BACK jelly, the title
    splat, the emote bubble's Body / Rim / Droplet4 / Swirls and the emote figure;
  - 2 reused: the gem and coin icons are pixel-identical to Group 367's uploads (`GemIcon`, `CoinIcon`).
  - Repeated art (the same icon in four cards, six emote figures…) shares one upload, but every
    part has its own ImageLabel, so any one can be swapped.

## Scaling: PC, console, mobile

- Sections (Header, Currency, Loadouts, Render, EmoteWheel, BackBtn) are sized and placed in scale
  units of the 1920×1080 design. Each keeps its shape with a `UIAspectRatioConstraint`
  (FitWithinMaxSize) and stays centred on its design spot. On screens that aren't 16:9 a section
  shrinks toward its centre, so edge sections sit a little in from the edge.
- Everything inside a section is in scale of its parent. `ScreenInsets = DeviceSafeInsets` (clear of
  notches); the Scaler keeps outline widths and shadows in proportion.
- **Checked in Studio** (a copy laid out in boxes of each size):

  | Screen | Scale | Result |
  |---|---|---|
  | iPhone SE 667×375, iPhone 15 safe area 734×372, 20:9 phone 844×390 | 0.34–0.36 | nothing off-screen, no section touches another |
  | iPad 1024×768, iPad Air 1180×820 | 0.53–0.61 | same |
  | Console 1280×720, Steam Deck 1280×800 | 0.67 | same |
  | PC 1920×1080 | 1.00 | every section exactly on its Figma rectangle (0.00 px) |
  | 2560×1080, 3440×1440, 4K 3840×2160 | 1.00–2.00 | same as 16:9, sections centred on their spots |

  At 1920×1080 the inner parts checked (title, renders, numbers, EDIT, page counter, + icon,
  counters, droplet, emote buttons, key, BACK) sit within 0.5 px of Figma, and every label is drawn
  at its full box height (no text squeezed by its width).
- **Small on phones**: at 375 pt tall, the card numbers are about 9–10 pt and the counters 12 pt.
  That is the design scaled down. If they should be bigger on touch, a `UIScale` on a section for
  touch devices is the quickest fix.

## Editing

- **Texts**: set `Text` on both `Shadow` and `Text` of a block, e.g. `Currency.Coins.Counter`,
  `Loadouts.PageNav.Counter` or `Loadouts.Edit3Btn.Title`. The keycap letter is the single label
  `EmoteWheel.Hub.Keycap.Key`. Boxes are wider than their text (card numbers fit two digits).
- **Selected card**: card 2 and Edit2 carry the selected look. To move it, swap the gradient,
  outline and glow (`UIShadow`) values between cards, or copy those children.
- **Pictures**: swap any `Image`. The art is coloured, so `ImageColor3` can only darken it.
- **Outline width / shadows**: edit the `BaseThickness`, `BaseOffset`, `BaseBlur` or `BaseSpread`
  attributes; the Scaler applies them at runtime.
- **Layout**: move or resize anything inside its section; move a section to move its whole group.

## Not wired yet

This is a draft template: nothing fills it, and its buttons do nothing. The live loadout screen is
`StarterGui.UI.LoadoutScreen` (Group 326), which the lobby code drives by its own part names.
Making Group 357 the live one means swapping it in under that name and matching or updating those
names in the code (see "To replace a live screen" in the import notes).

## Files

- `params.json`: the planner parameters (sections, renames, the BACK button flattened to one picture,
  PageNav moved into Loadouts, the emote buttons cut out of the swirl picture).
- `plan_raw.lua` (planner output) → `prepare.py` → `plan.lua`:
  - it cuts image-fill pictures to their exact node rectangle;
  - it crops the "Shade" layer to its droplet (Droplet4);
  - it merges near-identical pieces and reuses Group 367's gem / coin uploads;
  - it widens the card numbers.
  The planner now cuts image fills itself (`../figma_import/planner.js`).
- `build.lua`: `../figma_import/builder.lua` with this screen's plan and assets. It was fetched in
  Studio from a local `python3 -m http.server` (checksum checked) and run with `loadstring`. It
  refuses to overwrite an existing draft and reports any anchor that isn't 0.5, 0.5.
- `sheet.png` (2× sprite sheet), `rects.txt`, `pieces/` (first cut), `final/` (the uploaded PNGs),
  `pieces.json`, `uploads.json`, `assets.json`.
- `figma_group357.png`: the Figma render. `studio_preview.jpg`: the Studio edit view with the
  screen enabled (the grey 3D guns behind it are models in the place, not part of the screen).
