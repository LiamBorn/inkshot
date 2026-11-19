# Pick A Map — Figma import (2026-11-17)

The request: "Import this plan into Studio make sure to directly import the Figma Frame from "InkShotNew" page into WIP
1. Make sure to remove the current pick a map frame and replace it with the new one".

**The node:** Figma Splatoon UI `6bTQxv11dp3IMSu63qjgwm` › page **NewInkShot** `2214:918` (the user's "InkShotNew") › GROUP
**"Pick A Map" `2246:3225`**, 1920 × 1080: the user's copy of the plan's board (InkShot `2198:574`) with the ★ picks and
Luckiest Guy. LEVEL and the build / version line are not in this copy (the user removed them), so they were not imported.
Render: `figma_group.png`.

**Built:** `StarterGui.UI.Drafts.MapVotingScreen_PickAMap` in WIP (`--board`, Enabled = false): Frame 39, ImageLabel 38,
TextLabel 21; anchors off 0.5, 0.5: 0. This raw import is the source of the live template: `template_v3.lua` regrouped it
into `StarterGui.UI.MapVotingScreen` (Version "PickAMap"); see `../pick_a_map_plan/build/CHANGES.md`. The import itself stays
in Drafts.

## Tree (sections on one 16:9 board)

- **Header** — `Title` (PICK A MAP, Luckiest Guy), `Next` (NEXT!, hidden: the reveal shows it), `Underline` (the timer's track),
  `Timer` { `Fill`, `Shine` } (the binder drives both with UIGradients).
- **Cards** — `Card1`–`Card3`, each: `Plate`, `Inner`, `Photo` { `Picture` }, `Shade`, `Checker`, `Halftone`, `MapName`,
  `ModeTag` { `Pill`, `Label` }, `Replay` (REPLAY!), `Glow` (winner), voter samples (`Voter1` { `Splat`, `Head` } …), your
  `Ring`. Card3 also carries the Selected · Legendary plate pictures (R27–R32) the template reuses for every card.
- **PadHints** — `Vote` / `Choose` { `Glyph`, `Key` / `Arrows`, `Label` } (hidden; gamepad only at run time).

Left out on purpose: the board mask, the preview-only blurred world, Roblox's own top bar, the hidden reference, the hidden
rarity variants, the picture masks (the template clips the photo with a ring overlay instead), Card3's empty mask-only
"Card Texture", and the timer's mask window.

## Pictures (17 uploads; duplicates merged)

| Piece | Part | px | Asset id |
|---|---|---|---|
| R1 | Header/Underline | 1024 × 41 | 85566957341871 |
| R2 | Timer/Fill | 1024 × 41 | 101021030232415 |
| R3 | Card plate (Rest) | 806 × 564 | 122080963213856 |
| R4 | Card inner (Rest) | 836 × 594 | 93878495778640 |
| R5 / R17 / R30 | Photo/Picture (Tidewater / Testing Map samples) | 832 × 571 / 896 × 619 | 108337289662090 / 78558512893463 / 95315904924461 |
| R6 | Card shade (Rest) | 776 × 534 | 118632626736382 |
| R7 | Card checker (Rest) | 776 × 534 | 78079219974895 |
| R8 | Card halftone | 788 × 548 | 120170270444878 |
| R9 | Voter splat | 256 × 256 | 104354803303416 |
| R10 | Voter head (sample) | 150 × 150 | 132848446092332 |
| R27 | Winner glow | 1024 × 768 | 88194385459130 |
| R28 | Selected plate | 904 × 646 | 81915987476956 |
| R29 | Selected inner | 904 × 644 | 137595703296971 |
| R31 | Selected shade | 846 × 586 | 111275165134302 |
| R32 | Selected checker | 846 × 584 | 90069874869297 |

The card photos are samples: at run time the binder sets each card's picture from its map + mode (`MapPictures`).

## Pipeline and checks

`make_params.py` → `params.json` → `planner_tree.js` / `planner_run.js` (planner with `--store`) → `plan_raw.lua`
(hash-checked) → `fix_plan.py` → `plan_fixed.lua` → `sheet.png` + `raw/` → `prepare.py` → `final/` → `upload_image` →
`uploads.json` → `gen_build.py --board` → `build.lua` (28243 / 2221269168). Studio's HTTP is blocked (Assistant allowlist), so
`build_min.lua` (25292 / 2617133025) went in as a staged chunk with a length + checksum check.

Checks: `post_build` / `probe` (11 screen sizes, iPhone SE … 4K) / `inner`: max section error vs Figma 0.00 px, inner worst
0.00 px, nothing missing, every ImageLabel has a picture. The probe lists Cards × Header overlaps at 1080p: the Cards
section's box (with Card3's taller Selected plate and its glow) reaches into the underline's band, as drawn in Figma.

The importer learned **Luckiest Guy** for this import (planner: `LuckiestGuy`, TextSize = Figma size × 1.0, line height
1.0 em; builder: `Enum.Font.LuckiestGuy`).

## Not done

- The raw import is not wired itself: the live screen is the regrouped template (`template_v3.lua`).
