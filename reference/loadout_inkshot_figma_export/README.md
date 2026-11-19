# InkShot Loadout — Figma → Studio import (2026-10-15)

**Request (quoted):** "Now Build this with your recommendations 1. Make sure to import this into studio 2. After its
imported then start to work on it 3. Make sure the anchor point is set to 0.5 & 0.5 4. Replace the current loadout with
this one under WIP place owned by Liam X Night"

The plan it builds: `reference/loadout_inkshot/PLAN.md` (C1–C16 fixes, D1–D18 ★ decisions, M1–M15 motion). The go-live
record (binder, specs, swap, playtest): `reference/loadout_inkshot/build/CHANGES.md`.

## What the node is

- Figma file `6bTQxv11dp3IMSu63qjgwm` ("Splatoon UI"), page **InkShot**.
- The user's three groups stay untouched: **InkShotLoadout 880:601**, **InkShotLoadoutSelect 880:602**,
  **InkShotLoadoutLocked 921:2118**.
- Imported node: **group 938:146 "InkShotLoadout · Build" → frame 938:147 "Loadout"** at (6220, −1111), one 1920×1080
  frame that merges the three: Home (cards + abilities) and Select (buttons + search + list) as two hidden-or-shown
  sections, every tile state (Common / Uncommon / Rare / Epic / Legendary / Selected / Locked) as sample tiles, every
  button face (Equip green, Grey, Buy gold with coin, Preview purple, Skins blue), the card picture's five tier faces,
  a RANGE row (C4), and the big padlock. Built with `use_figma` from the three groups' layers, with PLAN.md's fixes
  (coins not dollars, row values with room for ▲ / ▼, ability tiles, etc.). Ids are in `figma_ids.txt`.
- Rotated 90° groups were converted to upright frames (24 of them) before planning; colour rect + Main Mask pairs
  were grouped into "Face" groups (945:146–163) so Figma renders the overlay blend itself (see Lessons).

## Studio result

`StarterGui.UI.Drafts.WeaponsScreen_Import` (Enabled = false, 335 descendants, never edited after the build). It is the
source of the runtime template `Drafts.WeaponsScreen_V2` (built by `../loadout_inkshot/build/lead/template_v2.lua`),
which is now the live `StarterGui.UI.WeaponsScreen` (see CHANGES.md).

```
WeaponsScreen_Import (ScreenGui, Scaler LocalScript)
└ Screen (DeviceSafeInsets) └ Board (16:9, --board)
  ├ Bg                          full-screen gradient (template moves it to Screen, Crop)
  ├ Title                       Frame{Shadow, Text} FitLine, 1100 px wide
  ├ KillsPill {Plate, Label, Count}
  ├ Currency {CoinCounter, CoinIcon, CoinAddBtn, GemCounter "0", GemIcon, GemAddBtn}
  ├ WeaponCard {Panel, Picture {Face, FaceCommon..FaceLegendary, ItemName}, Row1..Row6 {Label, Value}}
  ├ Render                      the big gun's spot (LoadoutStage)
  ├ BigLock                     padlock over a locked item (hidden)
  ├ Home {Abilities {Ability1..3}, Cards {PrimaryCard, SecondaryCard, UtilityCard}}
  ├ Select (hidden) {SearchBar, List {TileCommon, TileRare (+Locked, Lock, Price), TileEpic, TileLegendary,
  │                  TileSelected, TileUncommon}, Buttons {SkinsBtn, PreviewBtn, EquipBtn, GreyBtn, BuyBtn (+Coin)}}
  ├ BackBtn
  └ Version
```

- Buttons are ImageButtons (`…Btn`, the cards, the ability tiles, the list tiles); texts are TextLabels in
  Frame{Shadow, Text}; outlines are UIStroke with `BaseThickness` (the Scaler keeps them proportional).
- Recolour: the tile / card / button faces are baked pictures (tier colour + rays + halftone); swap the face image
  (the template keeps one face per tier as `Face_<Tier>` attributes), don't tint it.

## Pictures (33 uploads)

`uploads.json` holds `R<n> → rbxassetid://…` for the 33 unique pictures (`final/R<n>.png`); `assets.json` maps every
plan element (incl. the merged duplicates) to its asset. Raw Figma image fills are under `raw/` by SHA-1 prefix.
Uploaded in batches of 5–6 (a batch of 10 closed the connection).

## Pipeline (checksums `(h*31 + byte) % 2^32`)

1. `make_params.py` → `params.json`; `planner_run.js` (tree mode, then `--store`).
2. Sheet + plan: `plan_raw.lua` **128 elements, 13,145 bytes, hash 675976578 → MATCH**; `rects.txt`, `sheet.png`.
3. `fix_plan.py` → `plan_fixed.lua` (33 changes, listed in its docstring).
4. `prepare.py` → `final/` (33 pictures) + `pieces.json`.
5. Upload (33/33) → `uploads.json`.
6. `gen_build.py WeaponsScreen_Import "938:147 Loadout" --board` → `build.lua` **34,115 bytes, checksum 1277205009**:
   built with `anchors not 0.5,0.5: 0`, no MISSING ASSETS.
7. Checks (`post_build.lua`, `probe.lua`, `inner.lua`, `preview.lua`): 11 sizes (iPhone SE … 4K) no section off screen,
   max section error vs Figma **0.00 px**, inner worst **0.00 px**, every ImageLabel has an image; the only overlaps are
   Bg (full screen, by design) and Home × Select (shown one at a time). `studio_preview.jpg`, `compare.jpg`.

## Lessons (also in the skill's gotchas)

- Mixed normal + OVERLAY layers inside one tile dulled the bake (rays faint, orange instead of yellow). Grouping the
  colour rect with its Main Mask into a "Face" group lets Figma render the blend; then drop `blend="OVERLAY"` for those
  pictures in fix_plan so prepare.py doesn't bake them twice.
- Rotated 90° groups import as rotated frames: make them upright frames first (their ids change; update params).
- A text's UIStroke must be `Contextual`: `Border` draws a box around the label (the runtime template's own texts had
  this until 2026-10-15).

## Not done here

Wiring, the runtime template and going live are in `reference/loadout_inkshot/build/` (CHANGES.md). Currency purchase
(the + buttons) is on stand-by until the user gives the word.
