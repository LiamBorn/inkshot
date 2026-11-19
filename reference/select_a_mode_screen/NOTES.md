# SELECT A MODE board (Figma) — 2026-11-16

Figma "Splatoon UI" (`6bTQxv11dp3IMSu63qjgwm`), page InkShot (`863:146`):
GROUP **"Select A Mode" `2203:125`**, 1920×1080 at (-2068, -6045) — directly above "Weapon Loadout" (2158:226, at -2068, -4865)
and right of "Tasks Screen" (2176:328, at -5088, -6045). Not in Studio.

Reference: `ref_select_a_mode.webp` (2000×1301 video frame of another Roblox game, same game as the Pick A Map / Round End /
Weapon Loadout / Inventory / Tasks / News boards; game view y 159..1214). The "1 NIGHT ✓" plate behind the title is a world
name plate, not UI, so it was painted out of the background and not built.

## Mapping (source px → board)
X × 0.96. Centred parts (title, divider, close, cards, overlay): Y = (y − 159) × 0.96 + 33.6 (the 1055-row game view as a centred
1012.8 band). Top-anchored: Roblox top bar (17, 13.4). Bottom-anchored (party, build lines): Y = 1080 − (1214 − y) × 0.96
(= centred + 33.6). The hidden Reference is the game view at y 33.6 (1920 × 1012.8).

## Layers (bottom → top)
- Screen Mask (mask) · Game View (Preview Only · blurred lobby, not UI), locked = `art/game_view.png`
  (UI, name plate and the square overlay removed: squares filled from the gaps; `scripts/prep.py`)
- Square Overlay (ui-resources) = clone of the Tasks board's group (ui-resources Checkerboard Alt grid mask + white Colour fade),
  re-phased to this frame: lattice 10.99° / pitch 41.63 px (`scripts/fit_lattice.py`) → TILE 0.44405, origin (-59.43, -489.55)
  board-relative; colour 0 at the top-right → 31 % at the bottom-left (measured: 25 % at x 280 / y 1130, 0 above the cards on the right)
- Header: Divider (dashed) (navy #00051B 22 %, 7.5 px, dash 33.6 / gap 4.4), Title "SELECT A MODE" (Luckiest Guy 72.8, +0.34 spacing,
  drop shadow 4/5 r2 55 %)
- Mode Cards: Card · 1v1 / 2v2 / 4v4 (419.52 px apart), each = Frame (navy #00051B vector, top edge sags 4 px like the ref),
  Frame Grain (ui-resources) [Grain Mask + Grain 5 %], Key Art [Art Mask (the skewed inner quad) + Key Art (placeholder · reference
  crop) + Halftone Top 22 % + Halftone Bottom 30 %], Mode Label (Luckiest Guy ~98; the "v" at 0.87 of the digits' size — the ref's v
  is 60 px against 72 px digits; letter spacing 9–9.6; drop shadow 3/4 r4 70 %)
- Close Button = clone of the Tasks board's (Rim / Face vectors, rescaled to 99.8 wide); X switched to **Luckiest Guy** (the ref X is
  the angular one), −1.4° with the rim, fitted to the ref glyph box
- Party: Invite Button [Shadow 26 %, Plate #F4F3F3, Dots (ui-resources) = gradient alpha mask + halftone dots, Plus (navy #0F1A2B)],
  Party Leader [Frame #01041A, Inner #1B2134, Avatar Picture (placeholder · reference crop, cursor painted out), Crown (party leader)
  traced #FBCE09 + soft glow]
- Build Info = clone of the Tasks board's, refitted: this frame shows the lines bigger and white (branch + server id Montserrat Bold
  16.9 / 13.9, commit SemiBold 13.2 at 92 %), 1 px dark shadow; server id = this frame's
- Roblox Top Bar (core UI, not ours) = clone of the Inventory board's (chat badge hidden)
- Reference (hidden, locked) = `art/reference.png`

Counts after the fix pass: 9 live texts, 16 vectors, 30 rectangles, 23 groups, 0 components (1 frame inside the cloned top bar).

## Key art placeholder
`art/key_art.png` = the three cards' art merged where their labels differ (per pixel the brightest label-free sample, the median where
all three are clean; the leftover pixels under every label are filled), then the art's own dot bands median-smoothed so the
ui-resources halftone layers carry the dots. It is the other game's art — a placeholder. `art/key_art_raw.png` keeps the bands.

## ui-resources.com textures (credit — the site states no licence)
| Layer | ui-resources item | Creator | File | Prepared |
|---|---|---|---|---|
| Halftone Top / Halftone Bottom (all 3 cards), Invite Button dots | id 20 "Halftone" | **Sinister** | `ui_textures/dl/20/a.png` | recoloured: `art/tex_halftone_blue.png` (flipped, #164A96), `art/tex_halftone_navy.png` (#00051B), `art/tex_halftone_grey.png` (#D6D6DC); CROP fills keep the dots round (bands 277.9 × 60 / 72 texture px, dots 31.4 × 29.9) |
| Frame Grain (all 3 cards) | id 146164592 "Scratch texture" | not named | `ui_textures/dl/146164592/a.png` | reused the Tasks board's prepared grain image (same hash), 5 % |
| Square Overlay | id 97 "Checkerboard Texture (Alt)" | not named | `ui_textures/checker_alt.png` | reused the Tasks board's grid image (cloned group) |

Downloaded this session while choosing (cdn.ui-resources.com, each in its own `ui_textures/dl/<id>/` folder), not used:
18 + 19 "Halftone" by **Terry**, 21 + 22 + 24 "Halftone" by **Sinister**, 6 "Halftone" by **Lunifyy**, 1018 "Halftone Sequence" by **Draticl**.

## How it maps onto InkShot's live mode picker (nothing changed)
InkShot's live picker is the **GamemodeSelector** (`StarterGui.UI.GamemodesScreen`, Version "GamemodeSelector", Figma 1761:1111):
three mode cards (CTF / TDM / FFA) + party squares, opened from PLAY.
- Three tall mode cards ↔ the selector's three cards. This game splits by **team size** (1v1 / 2v2 / 4v4); InkShot splits by **mode**.
  1v1 ≈ InkShot's Duels (matchmaking: 1v1, bots after 12 s). **Corrected 2026-11-17** (code map of the plan,
  `reference/select_a_mode_plan/code_map/CODE_MAP.md`): 2v2 / 4v4 DO exist as `Duels2v2` / `Duels4v4` (4 / 8 seats, no
  button joins them today); the 10v10 / 20 is the lobby's own TestingMap round, not matchmaking (matchmade CTF / TDM are 4v4).
- "SELECT A MODE" + dashed divider ↔ the selector's header (title + 2 px header lines).
- Red X ↔ the selector's CloseX (Touch / All / None switch).
- "+" invite square + leader avatar with crown ↔ the selector's party squares ("+" opens Party, D22 PartyOverGamemodes; leader bubble).
- No search chip / found state / hover outline is shown in this frame.

## Files
`scripts/measure.py`, `scripts/measure2.py` (boxes, card edges, dashes), `scripts/fit_lattice.py` (overlay), `scripts/prep.py`
(art + traces + recoloured textures; run `python3 -I scripts/prep.py`), `scripts/fill.py` + `scripts/build.js.tmpl` → `work/build.js`
(first build; the fix pass is described above), `scripts/compare.py` (render vs reference), `scripts/sheet.py` (texture sheet),
`work/geom.json`, `compare/` (side-by-sides, zooms), `figma_render.png` (final render), `compare/side_by_side_final.png`.

## Check (2026-11-16)
Final render vs the reference (`compare/side_by_side_final.png`): title, divider, cards, labels, close, overlay grid and build lines line
up. Known differences: the key art is smoothed under the labels (hidden by them), the halftone bands are straight ui-resources dot rows
(the ref's dots are part of its art), the party + build lines sit 33.6 px lower than the centred reference band (bottom-anchored, like
the sibling boards), the crown and avatar are simplified.

## 2026-11-16 later — card frames restyled to the Pick A Map cards (user's working copy only)
The user copied the board into GROUP **"Teleporting" 2205:730** (at -8619, -7576; own blue-sky Background 2205:731, halftone bands
removed) and asked to restyle the three frames like the Pick A Map cards (Group 549 2131:227): "1 selected and 2 regular", keeping the
1st image's X / Y lengths. Done there only (the original board 2203:125 is unchanged). Script: `scripts/restyle_cards.js`.
- Every card keeps its box: 393.6 × 536.2 at the same place (the selected card's 7.26 white outline sits outside the box, as on the map card).
- `Card · 1v1 (regular · Common)` 2205:840 and `Card · 2v2 (regular · Rare)` 2205:851 = NonSelected style: `RaritiesBackgeound`
  (5 rarity variants, Common / Rare visible = navy #00051A; others hidden as on the map cards) + `RaritiesMain` (inset 7.62, #0C1832,
  drop shadow) — corner cuts top-right 10.35 × 8.34 and bottom-left 10.35 × 8.37 kept in px (points moved, never scaled).
- `Card · 4v4 (selected · Legendary)` 2205:862 = Selected style: `Background` (navy + white 7.26 OUTSIDE stroke) + `MainBackground`
  (inset 7.3, #0C1832 94 %, shadow); the tilt keeps the map card's angles: top edge rises 5.85°, left edge leans 3.58°, right 1.86°.
  4v4 is the selected one because the map board selects its rightmost card and the cursor in the original frame is on 4v4.
- Each card then: Key Art (the user's picture, re-masked to the inner plate and resized to cover it), `Shade` (the map cards' dark
  gradient), `Card Texture` / `Card Texture · Sunburst` (ui-resources checker 13 %, same cell size, top row only — the texture fades
  downward, a second row restarted it mid-card), Mode Label (unchanged).
- Removed: the old navy `Frame` + `Frame Grain (ui-resources)` of the three cards in the copy (ids 2205:841/842, 852/853, 863/864).
