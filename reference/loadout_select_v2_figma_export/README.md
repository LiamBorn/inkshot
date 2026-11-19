# LoadoutSelectNew import (Figma 1319:24 → StarterGui.UI.Drafts.EquipScreen_LoadoutSelectNewImport)

**Request (user, 2026-10-27):** "Studio is open, go with the recommendations and make it live 1. make sure to import it
from figma first into studio 2. Make sure its scaled for all devices Mobile, Console, and PC". The plan is
`reference/loadout_select_v2/PLAN.md` (§9 step 1: import the join frame, skip `Background (mock)`).

**What it is:** the join frame **LoadoutSelectNew** (Splatoon UI › InkShot, section "LoadoutSelectNew · plan
2026-10-27", frame `1319:24` at (54068, 427), 1920×1080) with the user's five weapon cards as the list. Imported with
the figma-roblox-ui-import skill into the WIP place as `StarterGui.UI.Drafts.EquipScreen_LoadoutSelectNewImport`
(`Enabled = false`, not live). The go-live turns a clone of it into the runtime template `Drafts.EquipScreen_V4`.

## Built tree (Board 16:9, every anchor 0.5, 61 parts: Frame 22, ImageButton 9, ImageLabel 19, TextLabel 11)

| Section | Parts |
|---|---|
| `Header` | `Bar` (native: black UIGradient 0 → 62 % → 0, left to right), `Label` "Map: Tidewater Plaza" (Builder Sans ExtraBold) |
| `Slots` | `Slot1-4` (ImageButtons 106) each { `Base` (native: black 34 % → 60 % top to bottom, UICorner 9) } |
| `Stroke` | native Frame 118, 12 px white UIStroke inside, UICorner 20 |
| `List` | `Card1` Golden (Common), `Card2` Golden (Uncommon), `Card3` Pump Shotgun (the Selected look), `Card4` Firework (Epic), `Card5` Funny Guy (Legendary) — ImageButtons 125 |
| a normal card | `Body` (native: the card gradient, UIShadow, clips) { `Bottom` (band picture), `Pattern` (diamond picture), `Lightning` (white picture + ImageColor3), `Shine` (native white 22 % → 0) }, `Render` (the user's art), `Title` (Frame { Shadow, Text }, FredokaOne, rarity UIStroke) |
| the Selected card | `WhiteFrame` (picture, shadow baked), `Panel` (picture: the slanted blue panel), `Render`, `Title` |

The mock `Background (mock)` and the `Content` wrapper were skipped; Content's four children are the sections.
`Render` / `Icon` in the slots are hidden in the join frame and were not imported (the template adds them).

## Pictures (`uploads.json`, `assets.json`; 19 picture slots → 15 uploads)

| Key | What | Asset |
|---|---|---|
| R1 / R5 / R12 / R16 | `Bottom` band: grey / green / pink / gold | 124417368175981 / 106168397966699 / 93703339315423 / 138907147723716 |
| R2 / R6 / R13 / R17 | `Pattern`: grey / green / pink / gold | 99532307432773 / 133473664146687 / 107767627840258 / 123203927821714 |
| R3 (+R7, R14, R18) | `Lightning` (white, tinted per card) | 71215399983063 |
| R4 (+R8) | Golden render (source 197d6c92) | 99516940861684 |
| R9 / R10 | Selected `WhiteFrame` / `Panel` | 101212069845909 / 117931627215082 |
| R11 / R15 / R19 | Pump Shotgun / Firework / Funny Guy renders | 113988606688560 / 100654560416751 / 98541555200987 |

`prepare.json` keeps R6 apart from R2 (two patterns that differ only in colour at 32 % alpha read as "render noise").

## Card kit (for the runtime cards, `kit/`)

White copies of the card layers so the template recolours one card per rarity with UIGradients (PLAN D3, §6). Cut
from a `Kit` frame of clones on the TEMP page (`kit/cut_kit.py`; boxes match R1 / R2 / R10, so they share their
positions). `KitBottom` is R1 with its colour made white.

| Key | What | Asset |
|---|---|---|
| KitBottom | normal band, white | 135815244464754 |
| KitNormPattern | normal diamond pattern, white | 126165810137132 |
| KitSelFill / KitSelBottom / KitSelPattern / KitSelLightning / KitSelShine | the Selected panel's layers, white (shine keeps its 22 % → 0 alpha) | 107095682141981 / 80097885247510 / 91862340561030 / 85345548961046 / 89021548534130 |
| KitPadlock / KitCoin | the locked card's padlock and coin (after-death frame 1319:157) | 103792645474144 / 117159179392416 |

All 24 uploads load (`ContentProvider` → Success on ImageLabels, 2026-10-27).

## Pipeline (checksums)

1. `make_params.py` → `params.json` (15 renames, 9 buttons, 4 `keep` card frames, scoped names, skip mock + wrapper).
2. Planner tree (51 elements, 19 pictures) → sheet on a TEMP page (1347:38, sheet 1347:39, 1863×264); stored plan len
   4806, hash 2280509889 → `plan_raw.lua` **MATCH**.
3. `fix_plan.py` → `plan_fixed.lua`: F1 card titles 117 px wide, centred.
4. `sheet.png` (download_assets ×2), `raw/` (5 sources), `prepare.py prepare.json` → 15 uploads.
5. `gen_build.py EquipScreen_LoadoutSelectNewImport "1319:24 LoadoutSelectNew" --board` → `build.lua` 25186 bytes,
   checksum 3241860199 → "built: Frame=22, ImageButton=9, ImageLabel=19, TextLabel=11 | anchors not 0.5,0.5: 0".
6. TEMP page deleted; the frame re-read afterwards: same bounds, same children.

## Checks

- `post_build.lua`: 11 UITextSizeConstraints removed.
- `probe.lua`: no design overlaps at 1080p; 11 sizes (iPhone SE 667×375 … 4K): nothing off screen, no new overlaps;
  **max section error vs Figma 0.00 px**; 6 labels, none squeezed.
- `inner.lua`: 51 plan parts, 61 boxes, **worst 0.00 px**, nothing missing, every ImageLabel has an image.
- `preview.lua` + screen_capture → `studio_preview.jpg`; `compare.jpg` = Figma (top) over Studio (bottom).

## Not done here

Not live and not wired: the go-live (`reference/loadout_select_v2/build/`) builds `Drafts.EquipScreen_V4` + EquipViewV4.
