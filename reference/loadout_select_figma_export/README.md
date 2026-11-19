# LoadoutSelect import (Figma 1014:147 → StarterGui.UI.Drafts.EquipScreen_LoadoutSelectImport)

**Request (user, 2026-10-17):** "Now make this plan live in WIP place owned by Night X Liam … 3. Import what I created from
figma into roblox". The plan is `reference/loadout_select/PLAN.md`; the build contract is
`reference/loadout_select/build/CONTRACT.md`.

**What it is:** the user's Figma frame **LoadoutSelect** (Splatoon UI › InkShot, group `1014:147` at (261, 5861),
1920×1080), including the SPAWN button they added (`Spawn` 1015:579). Imported with the figma-roblox-ui-import skill
into the WIP place as `StarterGui.UI.Drafts.EquipScreen_LoadoutSelectImport` (`Enabled = false`, not live). The
ls-binder session turns a clone of it into the runtime template `Drafts.EquipScreen_V3`; the lead swaps that in.

## Built tree (Board 16:9, every anchor 0.5, 421 parts: Frame 166, ImageButton 14, ImageLabel 91, TextLabel 150)

| Section | Parts |
|---|---|
| `Header` | `Pill` (black, 0.15 transparency, UICorner 40), `Label` "Map: Test Map" (FredokaOne, 650 px so long map names shrink inside the pill) |
| `Heading` | `Weapons`, `Abilities` (hidden) — FredokaOne, text shadow (Frame { Shadow, Text }) |
| `Slots` | `Slot1-3` (ImageButtons 135): `Base` (picture, Rotation −90 so it looks like Figma), `Stroke` (Slot1 only: 6 px white outside UIStroke, UICorner 5), `Render` (the placeholder gun), `Badge` { `Key` }, `Names` { `Legendary`, `Epic`, `Rare`, `Uncommon` (hidden), `Common` } each { `Bar` (blurred picture), `Text` (Frame { Shadow, Text } with the tier UIGradient + 1.1 px UIStroke) } |
| `List` | `Tile1-10` (ImageButtons 125, reading order: row 1 = 1-5, row 2 = 6-10) with the same insides as a slot (no Stroke) |
| `SpawnBtn` | `Face` (lime UIGradient #E1FF98 → #AFFF00 → #72CC00 top to bottom, UICorner 19), `Label` "SPAWN" (3.6 px dark UIStroke + 2 px shadow) |

The mock `Background` (baseplate picture) was skipped: the blurred world shows behind the screen.

## Pictures (14 uploads, `uploads.json` / `assets.json`)

| Key | What | Asset |
|---|---|---|
| R1 | slot Base (135) | rbxassetid://101556616076991 |
| R2 | Render (the placeholder water gun, from the source image 6449d453) | rbxassetid://102821673198330 |
| R3 / R4 / R5 / R6 / R7 | slot name bars: Legendary / Epic / Rare / Uncommon / Common | 92782960107244 / 92064458512999 / 104042968317783 / 109807198184598 / 79440068225802 |
| R22 | tile Base (125) | rbxassetid://106290654035907 |
| R24 / R25 / R26 / R27 (+R55) / R28 | tile name bars: Legendary / Epic / Rare / Uncommon / Common | 78695564092221 / 106625467063551 / 96394362221560 / 90321981478905 (+120341472020408) / 72229715077699 |

91 picture slots share these 14 (render-noise merges of identical bars / bases; R55 is a second Uncommon bar that was
just over the merge tolerance).

## Pipeline (checksums)

1. `make_params.py` → `params.json` (24 renames, 14 buttons, scoped names for the 13 cells; skip the Background).
2. Planner tree (285 elements, 91 pictures) → sheet on a TEMP page (1023:146, sheet 1023:147, 1890×1004) with the plan
   stored (len 28397, hash 2803832998).
3. `gen_plan.py` regenerated `plan_raw.lua` from its pattern → `plan_hash.py`: **MATCH**.
4. `fix_plan.py` → `plan_fixed.lua`: F1 straighten the 13 cells (Figma draws them rotated −90; Roblox can't clip inside a
   rotated frame): Base keeps r=−90, Render / Badge / Names upright at their upright spots; F2 Header.Label 650 px.
5. `sheet.png` (download_assets ×2), `raw/6449d453.png` (the render source); `prepare.py` → 91 pictures → 14 uploads.
6. Uploads in 3 batches (5 / 5 / 4); `gen_build.py EquipScreen_LoadoutSelectImport "1014:147 LoadoutSelect" --board` →
   `build.lua` 51063 bytes, checksum 172491354 → "built: Frame=166, ImageButton=14, ImageLabel=91, TextLabel=150 |
   anchors not 0.5,0.5: 0".
7. TEMP page deleted; the user's group re-read afterwards: same bounds, same 6 children.

## Checks

- `post_build.lua`: 150 UITextSizeConstraints removed (FitLine labels).
- `probe.lua`: no design overlaps at 1080p; 11 sizes (iPhone SE … 4K): nothing off screen, no new overlaps; **max section
  error vs Figma 0.00 px**; 82 texts, none squeezed.
- `inner.lua`: 285 plan parts, 421 boxes, **worst 0.00 px**, nothing missing, every ImageLabel has an image.
- `preview.lua` + screen_capture → `studio_preview.jpg`; `compare.jpg` = Figma (top) over Studio (bottom): same layout.

## Not done here

- Not live and not wired: the ls-binder session builds `Drafts.EquipScreen_V3` + EquipViewV3 from a clone of this; the
  lead swaps it in (build/lead/).
- The extra parts from PLAN §4 (check, padlock + price, SOON tag, arrows, hint, Back, pass tag) are added natively by the
  template builder, not drawn in Figma.
