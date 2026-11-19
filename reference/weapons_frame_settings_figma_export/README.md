# Weapons Frame & Settings import (Figma 1785:38), 2026-11-07

> "Now change the current Weapon Frames, Names of the Weapons, Bottom information to match the new design (See Image)
> 1. Import the "Weapons Frame & Settings" from figma into studio ..." (the user, relayed by the lead session)

**Where:** `StarterGui.UI.Drafts.WeaponsFrameSettingsScreen_Import` (WIP place, `Enabled = false`). It is the faithful
import; the live match HUD wears this design through a separate template (see
`reference/final_gameplay_hud/build/weapons_frame/CHANGES.md`).

**Node:** Splatoon UI `6bTQxv11dp3IMSu63qjgwm` > InkShot > group **Weapons Frame & Settings** `1785:38` (1920 x 1080 at
133, 15904). The group itself holds only a mock screenshot (`FinalGameplayHUD` > `Background` + an empty `Key Hints`
frame, both skipped) and the weapon name (`Rarities` 1791:706: five tier states, Legendary shown). The cards and the key
hints are **page-level overlays** laid over it: `Selected` 1791:655 (the held card, key 3), `NonSelected` 1785:569 (key
2) and 1785:611 (key 1), `Key Hints` 1785:452. HUD-style screen: no `--board`.

## Built tree (50 plan parts; Frame 18, ImageButton 5, ImageLabel 20, TextLabel 17)

- `GunSlots` (a planner group, 559 x 123 at 1332, 892): the name and the three cards, as the live GunSlots holds them.
  - `WeaponName` > `Legendary` (shown) / `Epic` / `Rare` / `Uncommon` / `Common` (hidden): each `Bar` (picture: the
    blurred tier strip, Figma layer blur 15) + `Text` (Frame > `Shadow` + `Text`: "Assassin's Talon", FredokaOne,
    the tier's 3-key horizontal gradient, black outline 1.1 px at 0.72, shadow 0, 2 at 0.58).
  - `Slot1` (Common), `Slot2` (Rare), `Slot3` (held, Legendary): ImageButtons, each `Back` (the tier's darker ring;
    white + ImageColor3 on the square cards, colour + white outline baked on the held one), `Main` (the tier colour + its
    drop shadow, one picture), `Shade` (dark to the bottom), `Texture` (the halftone, masked), `Badge` > `Plate`
    (white, painted #050507) + `Key` ("1" / "2" / "3").
- `KeyBar` (256 x 41 at 1638, 1015): `SettingsBtn` / `LobbyBtn` ImageButtons, each `Pill` (native: #050507, 13 px
  corners, 1 px #2B2E35 inner stroke), `Key` (FredokaOne 39.6 = Fredoka Bold 34.3, white, 2.5 px #050507 outline: "S" /
  "L" as drawn) and `Label` ("Settings" / "Lobby", 17.3).

## Pictures

20 sheet pictures, 16 uploads (`uploads.json`; R11 = R6, R13 = R8 (render-noise 2.4), R14 = R9, R15 = R10). Plus a
**Kit** for runtime recolouring (`kit_final/`, `kit.json` with each picture's box in its card's design px and its id),
cut from a Kit frame of clones on the TEMP page (white fills, no effects):

| Kit | What | Asset |
|---|---|---|
| K1 / K3 | the square (104) / held (114) card's Main, white | 105002821852344 / 124983412295367 |
| K2 / K4 | Main's drop shadow (0, 2, radius 6, 35 % black), made locally from K1 / K3 (Figma draws no shadow for a fully transparent fill) | 100193245885431 / 98925433133026 |
| K5 | the held card's Back fill, white | 122348714716017 |
| K6 | the held card's Back + its 3 px outside outline, white | 133340883792980 |
| K7 | the square card's Back, white (= R6, byte-identical: not uploaded) | 76981606484216 |

## Pipeline (no HTTP into Studio: the 11-04 allowlist block still holds)

1. `make_params.py` -> `params.json` (`groups` GunSlots from the name + the three overlay cards, `extra` the key hints,
   `skip` the mock screenshot and two empty mask groups, 38 renames to the live names).
2. Planner tree, then sheet mode with `--store` (one result held the whole 4050-char plan): `plan_raw.lua`,
   `plan_hash.py` MATCH 4050 / 2392704077; `rects.txt`.
3. `download_assets` of the sheet (`sheet.png`) and the Kit (`kit.png`) at 2x; the halftone source image `raw/3983a07f.png`.
4. `prepare.py` (20 -> 16), contact sheet `contact.png`, uploads in batches of 5-6.
5. `gen_build.py` -> `build.lua` (24468 / 961453936); comments stripped to `build_min.lua` (21489 / 1947508971), staged
   into a StringValue with `stage.py` (one chunk), checksum-checked, `loadstring`. Built with 0 anchors off 0.5, 0.5.

## Checks (Edit mode)

- 11 sizes (iPhone SE ... 4K): nothing off screen, no new overlaps (the design's own: the held card's Back / Main touch the
  Lobby key letter's box); max section error vs Figma 0.00 px; 12 labels, none squeezed.
- inner: 50 parts, 60 boxes, worst 0.00 px; every ImageLabel has its image.
- Visual: Studio couldn't draw while the Mac was locked; the go-live record has a redraw of the bound template
  (`build/check/redraw.py`) and the live playtest captures.
- The TEMP page was deleted; the group's bounds were unchanged afterwards.

## Not done here

- Wiring / the live HUD: done in the go-live (`reference/final_gameplay_hud/build/weapons_frame/CHANGES.md`).
- The hidden tier variants inside the cards were not imported as parts (the import shows the drawn state); the live
  template paints the tiers from the white Kit pictures (Cards.Frames.Tiers).
