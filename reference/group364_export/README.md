# Group 364 → `StarterGui.UI.Drafts.WeaponShopScreen_Group364` (WIP place, 2026-10-05)

Source: Figma "Splatoon UI" › Gameplay HUD › **Group 364** (node `407:784`, 1920×1080 at −1153, 8345), the
weapon shop redesign. Its parts:
- the RIFLES / SMGS / SHOTGUNS / SNIPERS / MISC tabs;
- the gem / coin bars;
- the weapon list (OWNED / FOR SALE / NORMAL CHEST);
- the big weapon render;
- the FAVORITE / CONTRACTS / CHARMS / SKINS / KILL FX buttons;
- BACK.

**Group 365** (`411:1567`), the MP5 stats card on the right, is a page-level layer laid over the group (not
its child), so it was imported too, as `StatsCard`. Not imported: **Background** (`407:785`), the
baseplate screenshot behind the screen.

## Where it lives

In **`StarterGui.UI.Drafts`**, like the other new imports.
- The game and the tests only bind the 12 screens directly in `StarterGui.UI`, so a draft breaks nothing.
- In Studio it is a normal ScreenGui; set `Enabled` to see it.
- The live `WeaponShopScreen` (Group 317 shop) is untouched.

## What was built

**Every GuiObject has AnchorPoint (0.5, 0.5)** (user request). Each Position is the object's centre, so
parts scale and tween around their middle. The builder checks this.

```
WeaponShopScreen_Group364        ScreenGui, Enabled = false
  Scaler                         LocalScript: outlines, shadows, text over 100 px, button Hover/Pressed
  Screen
    Tabs                         top: RiflesBtn / SmgsBtn / ShotgunsBtn / SnipersBtn / MiscBtn
                                 (ImageButtons > Face: Shine, Bubble, Bubble2, Gloss, GlossDot, Title, Outline;
                                 SMGS is the selected look: lime gradient, glow, Splatter)
    Currency                     top right: Gems / Coins (Bar > Outline, Counter, Icon, AddBtn)
    WeaponList                   left: Jelly (the jelly panel picture), Panel (Halftone, Splatter, Shine,
                                 Outline), Content:
      OwnedHeader / ForSaleHeader / NormalChestHeader   LineLeft, Label, LineRight
      Owned        Owned1Btn (dice Icon), Owned2Btn (Render, Check badge; the selected look: lime glow)
      ForSale      ForSale1Btn - ForSale6Btn (Render at 75 %, Lock badge)
      NormalChest  NormalChest1Btn - NormalChest2Btn (Render, Lock badge)
    Render                       centre: the big weapon picture (520×520, tilted 6°)
    StatsCard                    right: Art (the jelly frame picture), Panel:
      Title "MP5", KillsChip > Value "0 KILLS", Stat1 - Stat6 (Band on 1/3/5, Label, Value),
      Chart (Baseline, Shot1 - Shot10 > Bar (+ Gloss), Value; Caption, Outline),
      EquipBtn > Face (Shine, Title "EQUIPPED", Outline), Outline
    Categories                   bottom: FavoriteBtn / ContractsBtn / CharmsBtn / SkinsBtn / KillFxBtn
                                 (ImageButtons: Blob = the jelly picture, Icon, Pill > Shine, Outline, Title)
    BackBtn                      bottom left: Art (the red jelly), Title "BACK"
```

- **Names**:
  - Figma named all five bottom buttons "FavoriteBtn"; they are renamed after their labels.
  - The jelly groups ("Group 367") are `Jelly` / `Blob`.
  - The stats' "Counter" texts are `Value`.
  - Group 371's BACK is `BackBtn`.
- **Moved**: on SKINS and KILL FX the icon sat inside the jelly group (it would have been baked into the
  jelly picture), so it was lifted out. All five buttons have their own `Icon`.
- **Texts** (42): TextLabels in `FredokaOne` at 1.155 × the Figma "Fredoka Bold" size, with the dark
  outline (UIStroke).
  - Every text with a Figma drop shadow is a Frame holding `Shadow` and `Text`; the chart caption is a
    single label.
  - One-glyph boxes (the chart's 0–4) are widened to fit two digits.
- **Native, editable**: tabs, slot buttons, panels, chips, stat bands, chart bars and EQUIPPED are
  Frames / ImageButtons. They carry the Figma gradient (UIGradient), outline (UIStroke), corners
  (UICorner) and drop shadows / glows (UIShadow; `Spread` includes the outline, as Figma's shadows do).
- **Pictures**: only the painted art. 67 image layers use 39 images: 33 new uploads (`assets.json`) and
  6 reused from earlier imports. The reused ones are the big blaster render and the BACK jelly from
  Group 357, the gem / coin icons from Group 367, and the + button gloss and + glyph from Group 357.
  - Identical art (the same lock badge eight times, the same weapon twice…) shares one upload, but
    every part has its own ImageLabel.

## Scaling: PC, console, mobile

Sections are sized and placed in scale units of the 1920×1080 design:
- Tabs, Currency, WeaponList, Render, StatsCard, Categories, BackBtn.
- Each keeps its shape with a `UIAspectRatioConstraint` (FitWithinMaxSize) and stays centred on its design
  spot (centre anchors). On screens that aren't 16:9 a section shrinks toward its centre.
- `ScreenInsets = DeviceSafeInsets`. The Scaler keeps outline widths and shadows in proportion.

See "Checked" below.

## Editing

- **Texts**: set `Text` on both `Shadow` and `Text` of a block, e.g. `StatsCard.Panel.Stat1.Value`,
  `Tabs.SmgsBtn.Face.Title` or `Currency.Coins.Counter`.
- **Pictures**: swap any `Image`, e.g. a slot's `Render` or a category's `Icon`. The art is coloured, so
  `ImageColor3` can only darken it.
- **Selected looks**: `SmgsBtn` (tab) and `Owned2Btn` (slot) carry the design's selected style. Copy
  their gradient / outline / glow to move it.
- **Outline width / shadows**: edit the `BaseThickness`, `BaseOffset`, `BaseBlur` or `BaseSpread`
  attributes; the Scaler applies them at runtime.
- **Layout**: move or resize anything inside its section; move a section to move its whole group.

## Live since 2026-10-05

Later the same night the user made it the live `StarterGui.UI.WeaponShopScreen`; see
`../group364_live/CHANGES.md`. Group 317 is parked as `Drafts.WeaponShopScreen_Group317`. The notes below
describe the draft as imported.

## Not wired yet (as imported)

This is a draft template: nothing fills it and its buttons do nothing. The live shop is
`StarterGui.UI.WeaponShopScreen` (Group 317), driven by LobbyController's `WeaponShopScreen` binder by
its own part names.
- **Top bar**: in Figma the tabs (y 34) and the coin rows (y 26) sit under Roblox's 58 px top bar.
- **Making it live**: swap it in under that name, adapt the binder (see `../group357_live/CHANGES.md` for
  how the loadout screen was done), and move its whole content below the top bar as the live loadout
  screen does.

## Files

- `params.json`: the planner parameters.
- `plan_raw.lua` → `prepare.py` → `plan.lua`. The planner's plan was checked against a hash of the copy
  stored in Figma.
- `build.lua`: `../figma_import/builder.lua` with this screen's plan and assets, fetched in Studio from a
  local `python3 -m http.server` (checksum checked) and run with `loadstring`.
- `sheet.png` (2× sprite sheet), `rects.txt`, `final/` (the uploaded PNGs), `pieces.json`, `uploads.json`,
  `assets.json`.
- `figma_group364.png`: the Figma render. `figma_group364_with_card.png`: the same with Group 365 laid
  over it. `studio_preview.jpg`: the Studio view at 1919×1080 of a temporary copy with the Scaler's math
  applied, over a dark backdrop (the baseplate screenshot isn't imported).
- `probe.lua` / `inner.lua`: the Studio checks below (they fetch `plan.lua` from the same local server).
- **Planner fix made for this import**: a plain container holding buttons (the weapon grids) is no longer
  turned into one picture.

## Checked (Studio)

- **Build**: `Frame=165, ImageButton=24, ImageLabel=67, TextLabel=83 | anchors not 0.5,0.5: 0`. That is 340
  GuiObjects with the `Screen` root, all anchored at (0.5, 0.5). No asset is missing and all 67 images load.
- **Layout probe** (`probe.lua`) at 11 sizes: 667×375 (iPhone SE), 734×372, 844×390, 1024×768 (iPad),
  1180×820, 1280×720 (console), 1280×800 (Steam Deck), 1920×1080, 2560×1080, 3440×1440 and 3840×2160.
  - Nothing is off-screen at any size.
  - No section's parts overlap another's, except the one overlap in the design itself: FAVORITE's blob
    touches the weapon list's jelly by ~3 px in Figma too.
  - At 1920×1080 the sections are 0.00 px from Figma, and all 42 texts fill their box height.
- **Inner parts** (`inner.lua`, 1080p):
  - all 257 planned parts are found by name;
  - all 339 boxes (the parts plus each text's `Shadow` / `Text`) are within 0.00 px of Figma;
  - every ImageLabel has its image.
- **Look**: `studio_preview.jpg` matches the Figma render. The slot renders' mean colours are within 1/255,
  the 75 % FOR SALE renders included.
- **Small screens**: everything scales with the 1920×1080 design (×0.35 on a 667×375 phone, ×0.67 at
  720p). The smallest texts (the chart's 0–4, 16 px in Figma) come out ~6 pt on the smallest phones and
  ~11 px at 720p.
- `StarterGui.UI` still has exactly the 12 registered screens, and the draft is `Enabled = false`.
