# SETTINGS screen, 5 tabs (Figma) — 2026-11-17

Figma "Splatoon UI" (`6bTQxv11dp3IMSu63qjgwm`), page **NewInkShot** (`2214:918`, the user's "InkShotNew"):
GROUP **"Settings (5 tabs: General · Visuals · Keybinds · Crosshair · Audio)" `2299:2`** at (-1706, 5550), 10000 × 1080
(below the bottom row; first placed at y 4226, moved because "Profile · Badges (2 boards)" 2294:404 landed at (938, 4166)
while this was being built). Not in Studio.

| Board (1920 × 1080) | id | x |
|---|---|---|
| Settings · 1 General | `2294:571` | -1706 |
| Settings · 2 Visuals | `2296:138` | 314 |
| Settings · 3 Keybinds | `2296:296` | 2334 |
| Settings · 4 Crosshair | `2297:100` | 4354 |
| Settings · 5 Audio | `2297:238` | 6374 |

References: `ref_1_general.webp` … `ref_5_audio.webp` (2000×1301 video frames of another Roblox game — the same game as the
Pick A Map / Round End / Weapon Loadout / Inventory / Tasks / News / Select A Mode boards; game view y 161..1212).
The lobby, the "GUNS" sign and the "1 NIGHT ✓" name plate behind the tabs are world, not UI (plate painted out).
Names, copy and art are the other game's — placeholders.

## Mapping (frame px → board px)
X = 0.96·x, Y = 0.96·(y − 161) + 35 (the game view as a centred 1920 × 1009 band). Exceptions like the siblings:
Roblox Top Bar top-anchored at (16, 12); Build Info bottom-anchored (Y = 1080 − (1212 − y)·0.96).
Every text was fitted to its measured glyph box (`work/text_boxes.json`, `scripts/measure.py`).

## Layers (each board, bottom → top)
- **Board Clip** (mask 1920 × 1080): `Game View (Preview Only · blurred lobby, not UI)` locked = `art/game_view.png`;
  `Square Overlay (ui-resources)` = clone of SELECT A MODE's overlay (2242:3132) re-phased to this frame:
  10.99°, pitch 40.02 board px (TILE 0.44469), a square centre at board (-4.448, -103.105); `Colour` white 0 → 31.6 % along
  (163.7, 311.4) → (0, 1080) (fitted: `scripts/check_overlay.py`).
- **Settings Window**
  - `Tab Bar`: 5 × `Tab · <Name>` [Plate (active white + drop shadow 3.8/4.8; inactive #0A0514 42 % = Inventory's tabs),
    `Dots` (mask = plate shape + ui-resources dot tile: active grey dots, inactive black dots 35 %), Label (Luckiest Guy;
    active #040A51, inactive white + 2/2 shadow)]. Tabs 206 px wide on a 215 px pitch (AUDIO 212).
  - `Settings List`: Panel (#00051B 45 %, fitted against the Tasks capture of the same camera: `scripts/panel_fit.py`),
    Grain (ui-resources, 4 %), `List (scroll view · clipped)` [List Viewport mask + rows], Scroll Thumb (#ADACB3; General,
    Keybinds).
  - Each `Row · <Title>`: Row Face (#353545, slanted quad: rim corners 519→524.5 left, 1046.5→1034.5 right at any height),
    Row Rim (2 px #4A495E), Title (Luckiest Guy, white, 0/1.5 shadow), Caption (Inter Bold #9C9BA6 — the measured caption
    proportions match Inter Bold exactly, 30.2 vs 30.2), then the control:
    - `Slider` [Minus Button (Shape + Glyph), Track #22202C, Fill (cyan #02C3FE → #A6F2FF over the last 21 px), Plus Button,
      Value Box (Box + 3.5/3.5 shadow, Value Montserrat ExtraBold)]
    - `Toggle (on|off)` [Pill #00051A, Knob (on = green #04F3AE → #0AEC5D at the right; off = pink #F5017C at the left)]
    - `Dropdown` [Box + shadow, Value (Luckiest Guy #040519), Arrow (▼)]; General's SAFE AREA value is the live text
      "CONTROLLER" clipped after "CONTROLL" like the game (`Value (clipped like the game)`).
    - `Keybind` [Key 1 / Key 2 (Luckiest Guy), Unbind Button (trash: Lid, Can, X Mark)]
    - `Colour Swatch (white)` (Crosshair)
    - General's TOGGLE MATCH INFO row has `Hover Outline (white)` (3 px) and is named "(hovered)".
  - `Divider` (white 45 %, 8 px)
  - `Info Panel (hovered setting)`: Panel + Grain, [Crosshair Preview: Preview Box + 4 ticks], Title (Titan One — stand-in
    for the reference's unicase font, as on the Tasks board), Underline (white 29 %, 3 px), Description (Montserrat SemiBold
    #B9B6BD, line height 22.08, the game's line breaks).
  - `Close Button` = clone of SELECT A MODE's (2242:3198), scaled ×0.811 to this frame's box.
- `Build Info (dev build lines, not ours)` + `Roblox Top Bar (core UI, not ours)` = clones from the Tasks copy on NewInkShot
  (2214:1579 / 2214:1583); build lines refitted (Montserrat Bold, white), chat badge hidden. The build lines are the same
  build as the Tasks frame (same commit / branch / server id).
- `Reference (hidden · game view at 0.96, centred band y 35)` locked = `art/reference_<tab>.png`.

Counts (board 1): 30 texts, 55 vectors, 28 rectangles, 48 groups, 0 components (1 frame inside the cloned top bar).
All text is live; every part is its own layer.

## Textures (ui-resources.com — the site states no licence, so the creators are credited)
| Layer | ui-resources item | Creator | File | Prepared |
|---|---|---|---|---|
| Tab `Dots` (all tabs) | id 17 "Halftone" (Niki_Dots2) | **Niki** | `ui_textures/dl/17/a.png` | its dot rows re-packed from 18 to 9 px apart so the lattice matches the tabs (54.4 × 27 frame px, dots stay round), alpha normalised, ×4, recoloured: `art/tex_tab_dots_light.png` (#E4E5E7), `art/tex_tab_dots_dark.png` (black); TILE 0.3627 (`scripts/prep_textures.py`) |
| `Grain` (both panels) | id 146164592 "Scratch texture" | not named | `ui_textures/dl/146164592/a.png` | the Tasks board's prepared `art/tex_grain.png`; TILE 0.75, 4 % |
| `Square Overlay` | id 97 "Checkerboard Texture (Alt)" | not named | `ui_textures/checker_alt.png` | reused via the cloned SELECT A MODE overlay (Tasks' every-other-row grid), re-phased |

Downloaded this session while choosing (each in its own `ui_textures/dl/<id>/`), not used: 28 "Halftone" by **VNS**,
711989951 "White/black Halftone texture" (no author listed). Looked at, already on disk: 1, 2 (quelly), 334920866, 658310082, 94 (Terry).
The catalog listing used: `ui_textures/catalog/api_resources_2026-11-17.json`.

## How these tabs map onto InkShot's live settings (nothing changed)
Live = **FinalSettings** (`StarterGui.UI.SettingsScreen`, Design "Final": General / Audio / Graphics / Controls; no Account page),
per memory final-settings-build / final-settings-pages / settings-live:
- **GENERAL** → FIELD OF VIEW ↔ Graphics "Field Of View"; CONTROLLER SENSITIVITY ↔ Controls "Sensitivity" (InkShot has one
  sensitivity + Aim Sensitivity, not a controller-only one); CONTROLLER DEADZONE, AUTO FIRE, SCROLL WHEEL EQUIP, TOGGLE MATCH
  INFO: no InkShot setting; SAFE AREA ≈ Graphics "UI Scale" (closest, not the same).
- **VISUALS** → SHADOWS ↔ the live Shadows field (DisplaySettingsController); SHOW DEATH EFFECTS ≈ Particles (caps effects,
  not an on/off for the death burst); PREFERRED TEAM COLOR ≈ Colorblind Mode (team ink colours); REDUCED VIGNETTES,
  SHOW NAMETAGS, SHOW VERIFIED BADGE, DAMAGE MARKER TYPE: none (damage numbers have a dev Look switch, not a player setting).
- **KEYBINDS** ↔ the Controls page's key binds (rebind passed the 11-02 playtest); INSPECT ITEM V = InkShot's V inspect,
  RELOAD R, SLIDE C, SLOT 1/2 = hotbar slots. The trash "unbind" button has no InkShot equivalent yet.
- **CROSSHAIR** ↔ the Graphics page's crosshair section; OVERRIDE SPECIAL ↔ InkShot's per-class CrosshairRig (a "use default
  crosshair for every class" switch would be the match).
- **AUDIO** ↔ the Audio page: MASTER / MUSIC / SOUND EFFECTS VOLUME map 1:1; VISUALIZE SOUND EFFECTS: none (InkShot has
  Announcer, Hit Sounds, Mute In Background instead).
- The info panel (hovered setting's title + description) has no counterpart in FinalSettings (descriptions sit in the rows).

## Check (2026-11-17)
`compare/side_by_side_final.png` (reference left, Figma right, window area of all five), `compare/final_<tab>.png`,
`figma_render.png` (board 1). Mean absolute difference in the window area 5.7–7.8 / 255.
Fixed during the check: the clipped dropdown showed one letter too many; cloned top bar's chat badge; build lines too
small / spaced; info titles over-spaced ("JUMP") or overflowing (Titan One is wider than the unicase font) → now fitted to
the binding dimension, bottom-aligned.
Known differences: info titles use Titan One (the reference's font is a unicase one with lowercase e/n/u); the cursor-hovered
tab (KEYBINDS / CROSSHAIR / AUDIO in refs 2–5) is drawn ~5 % bigger in the game and is not scaled here; the "1 NIGHT" plate
and cursor are not built; build lines sit at the screen bottom (bottom-anchored, like the siblings); the lobby under the
panels is partly inpainted (preview only).

## Files
`scripts/measure.py` (glyph boxes), `scripts/gen_spec.py` (geometry → `work/spec_<tab>.json`), `scripts/build.js.tmpl` +
`scripts/fill.py` (one board per call) and `scripts/build_multi.js.tmpl` + `scripts/fill_multi.py` (two per call),
`scripts/game_view.py` (background + references), `scripts/panel_fit.py`, `scripts/tab_fit.py`, `scripts/fit_lattice.py`,
`scripts/check_overlay.py`, `scripts/prep_textures.py`, `scripts/compare.py`, `scripts/gridcrop.py`, `scripts/scan.py`.
Run the Python with `python3 -I` (it adds the user-site path for PIL itself).
