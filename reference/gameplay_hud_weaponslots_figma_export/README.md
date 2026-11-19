# WeaponSlots import (Figma 1098:2766) — 2026-10-19

> "Now add this import the WeaponSlots within the WIP place and Look at the plan and implement it 1. Go with all the
> recommendations 2. Make sure it is working correctly within the match 3. Make sure the name of the weapons on the
> outside of the boxes stays the same of how it currently looks with the blur" (Liam)

**Where:** `StarterGui.UI.Drafts.GameplayHUDWeaponSlotsScreen_Import` (WIP place, `Enabled = false`, not live).
It is the import step of B7 (weapon slots) in `../gameplay_hud_trythis/PLAN.md` §9. Points 2 and 3 of the request are
about the live HUD, so they belong to the live build, not to this import (see "Not done here").

**Node:** Splatoon UI `6bTQxv11dp3IMSu63qjgwm` › InkShot › Trythis `1059:1884` › group **WeaponSlots** `1098:2766`,
553 × 134 at (1338, 882) of the 1920 × 1080 Trythis frame: bottom right, above the key hints. HUD-style screen: no
`--board`, every section keeps its own aspect lock at its design spot.

## Built tree (49 plan parts)

Four sections under `Screen`. Counted from the plan, the builder makes 65 instances: Frame 21, ImageButton 3,
ImageLabel 22, TextLabel 19.

- `Slot1` (grey, Figma 1098:2692) and `Slot2` (green, 1098:2676): the square cards, ImageButtons 112 × 112.6.
  - `Face` (Frame 100 × 100, clips its layers): native gradient + `UIShadow`.
    - `Bottom` (picture): the darker lightning-edged base.
    - `Pattern` (picture): the diamond pattern.
    - `Band` (picture, white, tinted): the lightning band.
    - `Shine` (Frame, native white gradient): the top shine.
  - `Render` (picture): the gun. It sits beside `Face`, not in it, so it can lean out of the card's top.
  - `Title` (Frame) > `Shadow` + `Text` labels: "GOLDEN", white FredokaOne with an outline in the card's dark colour.
    FredokaOne because Roblox has no Titan One (the font Figma uses): the built-in fonts and the Creator Store font
    search were checked, neither has it.
  - `Badge` (Frame 25 × 25, top-right corner) > `Glass`, `Gloss` (pictures) and `Key` (TextLabel "1" / "2", black).
- `Slot3` (the held blue card, 1098:2702): ImageButton 133 × 134.
  - `Frame` (picture): the white frame, its drop shadow and inner shadow are in the picture.
  - `Panel` (picture): the tilted blue panel as ONE picture; its mask clips every layer inside it.
  - `Render` (the pump shotgun), `Title` (Shadow + Text, "PUMP SHOTGUN"), `Badge` (Glass, Gloss, Key "3").
- `WeaponName` (Frame 172 × 29, 1098:2722, left of the cards): five tier states `Legendary` (visible), `Epic`, `Rare`,
  `Uncommon`, `Common` (hidden). Each is `Bar` (picture: the blurred glow in the tier's colour) + `Text` (Frame >
  `Shadow` + `Text` labels, "Assassin's Talon" in FredokaOne with the tier's gradient).

Each badge's inner wrapper group (…2761, …2749, …2743) is skipped; its Glass / Gloss / Key sit directly in `Badge`.
Buttons: `Slot1-3` only (no picture, `AutoButtonColor` off; nothing is connected to them).

## Recolouring

| Part | Made of | Recolour by |
|---|---|---|
| `Face` | `UIGradient` (vertical: light, then the body colour from 60 %) + `UIShadow` (offset 0, 2, blur 4, #0A2A5A, transparency 0.78) | the gradient's colours (grey #FFFFFF → #D2D2D2, green #BDF6C2 → #A8EEA6); the shadow's Color / Transparency |
| `Bottom`, `Pattern` | pictures with the colour baked in (a grey and a green version) | swap the picture |
| `Band` | white picture | `ImageColor3` (green #02C70E, grey #737373) |
| `Shine` | native white `UIGradient`, 22 % → 0 % opaque, top to bottom | its `UIGradient` |
| `Render` | picture | swap the picture |
| `Title` | `Text`: white + `UIStroke` 0.79 px; `Shadow`: offset (0, 0.74), same colour, transparency 0.1, own `UIStroke` (held card: 0.66 px, offset 0.62) | the outline colour on both labels: green #0B7A22, grey #565656, blue #0B5BB4 |
| `Badge` | `Glass` / `Gloss` pictures (colour baked), `Key` black text | `Key.TextColor3`; swap the two pictures |
| `Slot3.Frame` | white picture, shadows baked in | `ImageColor3` tints the whole picture |
| `Slot3.Panel` | one picture, blue baked in | a new picture only (the live row uses white layer silhouettes for native colours) |
| `WeaponName.<Tier>.Text` | horizontal 3-key `UIGradient` + black `UIStroke` 1.1 px, transparency 0.72; `Shadow`: offset (0, 2), black, transparency 0.58 | the gradient: Legendary #FFEA00 → #FF8000 → #FFEA00, Epic #FF00EE → #9900FF → #FF00EE, Rare #6EFFF3 → #0095FF → #6EFFF3, Uncommon #70FF91 → #00BC2C → #70FF91, Common #FFFFFF → #9C9C9C → #E0E0E0 |
| `WeaponName.<Tier>.Bar` | glow picture in the tier's colour | swap the picture per tier |

## Pictures (22 pictures, 16 uploads)

Sizes are the uploaded px. `prepare.json` `no_merge: ["R8"]` keeps the grey Pattern (R8) apart from the green one (R2).
Merged into another upload: R9 → R3, R10 → R4, R11 / R16 → R5, R12 / R17 → R6.

| Upload (px) | Also used as | Used by | Asset id |
|---|---|---|---|
| R1 (204 × 72) | | Slot2.Face.Bottom (green) | 102204712334281 |
| R2 (204 × 204) | | Slot2.Face.Pattern | 89930723211186 |
| R3 (204 × 32) | R9 | Slot2.Face.Band, Slot1.Face.Band (white, tinted) | 76670733653826 |
| R4 (256 × 233) | R10 | Slot2.Render, Slot1.Render (the "GOLDEN" gun) | 107057488283069 |
| R5 (54 × 54) | R11, R16 | Glass of the three badges | 115318277157853 |
| R6 (54 × 54) | R12, R17 | Gloss of the three badges | 80390862785093 |
| R7 (204 × 72) | | Slot1.Face.Bottom (grey) | 98831892698673 |
| R8 (204 × 204) | | Slot1.Face.Pattern | 117833700659175 |
| R13 (274 × 274) | | Slot3.Frame | 106148033825123 |
| R14 (238 × 240) | | Slot3.Panel | 128735171855431 |
| R15 (242 × 256) | | Slot3.Render (the pump shotgun) | 113988606688560 |
| R18 (408 × 78) | | WeaponName.Legendary.Bar | 75142829051372 |
| R19 (408 × 78) | | WeaponName.Epic.Bar | 111532667129882 |
| R20 (408 × 78) | | WeaponName.Rare.Bar | 112818752627042 |
| R21 (408 × 78) | | WeaponName.Uncommon.Bar | 135343750403994 |
| R22 (408 × 78) | | WeaponName.Common.Bar | 75972429909513 |

`uploads.json` holds the 16 ids, `assets.json` all 22 (merges expanded). The group's three raw images are in `raw/`
(named by the first 8 hex of their SHA-1): `197d6c92` the "GOLDEN" gun (source of R4 / R10), `35de08b9` the pump
shotgun (R15), `0f83ed96` the 128 px diamond tile (not used: the Pattern pictures are rendered).

## Plan fixes (`fix_plan.py`: `plan_raw.lua` → `plan_fixed.lua`)

- **Title:** the `Titan One` font key is dropped, so the builder uses FredokaOne at its size factor (1.155 × Figma px):
  11.13 → 12.86 px on the square cards, 9.45 → 10.91 px on the held card. The boxes get the card's room, centred
  (92 px on a 100 px card, 100 px on the held card), so a longer skin or gun name shrinks only when it must.
- **Key:** the badge numbers' box goes from 12.5 to 22 px wide, centred (the gamepad's d-pad arrows are wider than a digit).
- **Top-level parts** (Slot1-3, WeaponName) move by (+1338, +882): the planner's root is the group (553 × 134), the builder
  places sections on a 1920 × 1080 design, and the group sits at (1338, 882) in the Trythis frame.
- Nothing else: the name states, faces and badges stay as drawn. `plan.lua` is `plan_fixed.lua` wrapped in `{ }`
  (the input of `inner.lua`).

## Scaling

- Everything is in Scale inside four aspect-locked sections (`UIAspectRatioConstraint`), each centred on its design spot
  of the 1920 × 1080 frame; every GuiObject has AnchorPoint 0.5, 0.5 (the builder sets it); `ScreenInsets` is
  `DeviceSafeInsets`. Section boxes at 1080p (left, top, w × h): Slot1 1518, 902.95, 112 × 112.7; Slot2 1638, 903,
  112 × 112.6; Slot3 1758, 882, 133 × 134; WeaponName 1338, 987, 172 × 29.
- A section keeps its spot as a fraction of the screen and scales by min(W / 1920, H / 1080), so on a wider screen the
  row drifts a little away from the right edge.
- The `Scaler` script (runs in play only) keeps `UIStroke` thickness and `UIShadow` blur / offset / spread in proportion
  (the `Base…` attributes) and keeps one-line texts at size past Roblox's 100 px text limit.

## Pipeline (figma-roblox-ui-import skill)

`plan_hash.py`, `prepare.py` and `gen_build.py` are the skill's scripts (`~/.claude/skills/figma-roblox-ui-import/scripts/`).

1. `make_params.py` → `params.json`: 44 renames, 5 keeps (the two card Faces and the three Badges stay split into layers),
   3 skips (the badge wrappers), 9 moves (their parts up into the Badge), 3 buttons (Slot1-3). Names follow the live
   GunSlots contract: Slot1-3, WeaponName.<Tier>.Bar / Text.
2. The planner run in Figma (`planner_run.js`, store mode; all 49 parts fit the first 60).
3. `save_plan.py` → `rects.txt` (R1-R22) and `plan_raw.lua`; `plan_hash.py` → **MATCH** (4567 chars, hash 32285193).
4. The sheet at 2× → `sheet.png` (3658 × 368); the group's three raw images → `raw/` (`dl_raw/` has them as downloaded).
   `figma_render_1x.png` (568 × 142) and `figma_group_2x.png` (1136 × 284) are Figma's own renders of the group.
5. `fix_plan.py` → `plan_fixed.lua` (above).
6. `prepare.py` with `prepare.json`: 22 pictures → 16 uploads in `final/`.
7. Upload → `uploads.json`, `assets.json`.
8. `gen_build.py GameplayHUDWeaponSlotsScreen_Import "1098:2766 WeaponSlots"` → `build.lua` 24956 bytes, checksum
   3374102891 (h = h × 31 + byte, mod 2^32, as the Studio loader computes it).
9. Checks (below), then `preview.lua` + a capture.

## Checks

- `post_build.lua`: 19 UITextSizeConstraints removed (the one-line labels: 3 Titles × 2, 3 Keys, 5 names × 2).
- `probe.lua`: the only overlaps in the design at 1080p are the name's glow `Bar` over `Slot1` (its right end reaches 8 px
  into the card), as drawn. At all 11 sizes (iPhone SE 667 × 375 … 4K 3840 × 2160): no section off screen, no new
  overlaps, max section error vs Figma 0.00 px. No squeezed texts.
- `inner.lua`: 49 parts, 65 boxes, worst 0.00 px, nothing missing.
- `studio_preview.jpg` is the capture (1910 × 1080, a little narrower than the design, so sections sit at their
  screen-relative spots); `compare.jpg` stacks Figma (`figma_group_2x.png`, above) over Studio (below). Layout, colours,
  badges and the name's glow match. The card titles read lighter than Titan One's (FredokaOne).

## Not done here

- Not live and not wired: nothing reads this draft. The live card row is a separate build by the lead in
  `../gameplay_hud_trythis/build/weapons/`, made from white layer silhouettes so each rarity colour is native
  (plan D23: the card wears the gun's rarity). This import's baked grey / green / blue pictures are the look reference.
- The live weapon name stays the existing GameplayHUDNew one: the user asked for it to look as it does now, with the
  blur. The draft's `WeaponName` (five tier states) is only the Figma reference.
- "Working correctly within the match" is the live build's playtest, not an import check.
- Not recorded in this folder: the Figma TEMP page / sheet / stored-plan node ids, the Studio `built:` line, the upload
  port and batches.
