# Group 362 → `StarterGui.UI.Drafts.LoadoutEditScreen_Group362` (WIP place, 2026-10-05)

> **Later the same day this draft became the live `StarterGui.UI.LoadoutEditScreen`**. The MELEE card is now
> the Utility card (`UtilityBtn` / `UtilityLabel` "UTILITY"); the old editor is `Drafts.LoadoutEditScreen_Group332`.
> Changes, binder and tests: `../group362_live/CHANGES.md`. The notes below describe the import itself.

Source: Figma "Splatoon UI" › Gameplay HUD › **Group 362** (node `398:4163`, 1920×1080 at −1153, 7106), the
"LOADOUT 2" loadout editor. No other layers sit over it on the page. Not imported: **Background**
(`398:4164`), the baseplate screenshot behind the screen.

## Where it lives

In **`StarterGui.UI.Drafts`**, like the other new imports.
- The game and the tests ignore drafts.
- In Studio it is a normal ScreenGui; set `Enabled` to see it.
- The live `LoadoutEditScreen` (Group 332) is untouched.

## What was built (282 objects)

**Every GuiObject has AnchorPoint (0.5, 0.5)** (user request): each Position is the object's centre. The
builder checks this and reported 0 exceptions.

```
LoadoutEditScreen_Group362       ScreenGui, Enabled = false
  Scaler                         LocalScript (copy of ResultsScreen.Scaler): outlines, shadows, the big
                                 title, the + button's hover / pressed layers
  Screen
    Header                       top left
      TitleSplat                 the blue splat (picture)
      Title                      "LOADOUT 2" (Shadow + Text), tilted 6.6° as in Figma
    Currency                     top right
      Gems / Coins               Bar > Outline, Counter, Icon (picture), AddBtn > Shine, Outline, Icon (+);
                                 the gems + also has StateHovered / StatePressed, as in Figma
    Preview                      centre
      Render                     the big weapon picture, tilted 6°
    Slots                        left
      PrimaryBtn / SecondaryBtn / MeleeBtn   ImageButtons: Splatter, Shine, Icon (weapon picture), Outline,
                                             WeaponName "MP5" / "PISTOL" / "KNIFE"
      PrimaryLabel / SecondaryLabel / MeleeLabel
    Abilities                    bottom left: Ability1Btn-Ability3Btn (Shine, Icon, Outline), AbilitiesLabel
    Passives                     bottom centre: PassivesLabel "PASSIVE ABILITIES!", Passive1Btn / Passive2Btn
    Kill                         right: KillEffectLabel, KillEffectBtn, KillIconLabel, KillIconBtn
    Footer                       bottom left
      BackBtn                    ImageButton: Blob (the red jelly, picture), Label "BACK"
```

- **Pictures**: 11 new uploads (`assets.json`).
  - **Exported from Figma** (`layers/`), through a 2× sheet on a temporary page that has since been
    deleted:
    - the title splat with its glosses;
    - the BACK jelly, without its text;
    - the empty-slot glyph (⊘). It is used for Kill Effect and both passives, at 55 % as in Figma.
  - **Figma's own source images** (512×512), uploaded unchanged:
    - the weapons: MP5, used for both the card and the big render, plus Pistol and Knife;
    - the three ability icons and the kill icon;
    - the cards' splatter texture, tiled at 50 % and 4 % opacity as in Figma.
  - **Reused**:
    - the gem, coin and + from Group 367;
    - the gloss texture (`rbxassetid://98182048205516`) from the loadout screens.
- **Native, editable**:
  - Cards and slot buttons: dark gradient panels with outline, drop shadow, shine and inner rim.
  - The currency bars and + buttons.
  - All 14 texts: FredokaOne at 1.155 × the Figma "Fredoka Bold" size, with a UIStroke outline and a
    `Shadow` copy for Figma's drop shadow.
- **Tilted parts**: the title (6.6°), the big render (6°) and the knife (42°) keep Figma's angles through
  `Rotation`. Figma counts degrees anticlockwise and Roblox clockwise, so the signs flip.
- **Names**:
  - Figma's card text "Name" became `WeaponName`, because a child named "Name" hides `Instance.Name`.
  - The card picture is `Icon`. The live editor's slots use `WeaponName` and `Icon` too.
- **Shadows**: each `UIShadow` grows by its outline (`Spread` = 2 × the outline width). A UIShadow ignores
  its frame's UIStroke, but Figma's shadow includes it.

## Scaling: PC, console, mobile

- **Layout**: sizes and positions are scale units of the 1920×1080 design.
  - Each section keeps its shape with a `UIAspectRatioConstraint` (FitWithinMaxSize) and stays centred on
    its design spot.
  - `ScreenInsets = DeviceSafeInsets`.
- **Scaler script**: scales outlines and shadows (`BaseThickness`, `BaseOffset` / `BaseSpread`) with the
  screen.
  - **Big title**: "LOADOUT 2" is 90 px in Figma, which needs a 104 px line. Roblox draws text at most
    100 px tall, so the Scaler draws it at 100 and enlarges it with a `BigText` UIScale ("FitLine").
  - **In game**, `Client/UI/UiScale` does the same for live screens.
- **The Preview section** is the render's own 600×600 square. Figma's tilted 659 px box overlaps the
  ABILITIES label by 6 px; the picture's corners are transparent either way.
- **Checked in Studio**: a copy of `Screen` was laid out in boxes of each size.
  - Sizes: iPhone SE 667×375, iPhone 15 safe area 734×372, 20:9, iPad 4:3, iPad Pro, console 1280×720,
    Steam Deck 16:10, 1920×1080, 3440×1440, 5120×1440 and 3840×2160.
  - Nothing goes off-screen and no section overlaps another.
  - The gap between the slot cards and the weapon is 28 px on the smallest phone and 80 px at 1080p.
- **Small on phones**: on a 375 pt tall phone the card names ("MP5") are about 9 pt and the section labels
  about 13 pt. That is the design scaled down as it is.

## Editing

- **Texts**: set `Text` on both `Shadow` and `Text` of a block, e.g. `Slots.PrimaryBtn.WeaponName` or
  `Header.Title`. Boxes are wider than their text, so values keep their size.
- **Pictures**: swap any `Image`: `Preview.Render`, a card's `Icon`, an ability's `Icon`, `KillIconBtn.Icon`.
  - Empty slots show the glyph at `ImageTransparency` 0.45. Set it to 0 when a slot gets a real icon.
  - The buttons have no image of their own. You can set one.
- **Outline width / shadows**: edit the `BaseThickness`, `BaseOffset` or `BaseSpread` attributes; the
  Scaler applies them.
- **Layout**: move or resize anything inside its section. Move a section to move its whole group.
- **Tilt**: change a part's `Rotation`.

## Not wired yet (done later: see `../group362_live/CHANGES.md`)

This is a draft template: nothing updates it and the buttons do nothing.

The live loadout editor is `StarterGui.UI.LoadoutEditScreen` (Group 332). Its binder,
`LobbyController/Screens/LoadoutEditScreen`, expects a different set of parts:
- `Header.Title`;
- `Slots.Primary` / `Secondary` / `Utility` / `Abilities`, each with `WeaponName` + `Icon`;
- `Buttons.*`, `CloseBtn`.

Making 362 the live editor means a binder change like the lobby's (`../group367_live/CHANGES.md`). Group 362
also has slots the game doesn't have yet: melee, passives, kill effect / icon.

## Files

- `build.lua`: the builder. It was run in Studio by fetching it from a local `python3 -m http.server`
  with `HttpService:GetAsync` + `loadstring`; the checksum was checked first. It refuses to overwrite an
  existing draft and reports any anchor that isn't 0.5, 0.5.
- `layers.json`: each layer's file, design rectangle, sha1 and asset. `assets.json`: the asset ids.
- `layers/`: the 11 uploaded pictures. `raw/`: Figma's source images as downloaded (`raw_*.bin`, matched
  to their fills by SHA-1). `sheet_2x.png`: the exported sheet.
- `figma_group362.png`: the Figma render. `studio_preview.jpg`: Studio at 1920×1080. That shot is an
  unsaved copy with the Scaler's sizing applied, because scripts don't run in Edit mode.
