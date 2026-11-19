# PARTY / INVITE board (Figma) — 2026-11-17

Figma "Splatoon UI" (`6bTQxv11dp3IMSu63qjgwm`), page **NewInkShot** `2214:918` (the user calls it "InkShotNew"):
GROUP **"Party Invite" `2286:31`**, 1920 × 1080 at (3158, 2846). It sits right of the Select A Mode copy (`2242:3129`, at 938, 2846)
and below the Rocket Launcher HUD (`2214:1194`, ends at y 2293). Space x 3158..5078, y 2846..3926 is taken. Not in Studio.

Reference: `ref_party_invite.webp` (2000 × 1301 video frame of another Roblox game, the same game and session as the Pick A Map /
Round End / Weapon Loadout / Inventory / Tasks / News / Select A Mode boards; game view y 159..1214). The "1 NIGHT ✓ @nightycode"
plate behind SEARCH is a world name plate, not UI: painted out of the background and not built.

## Mapping (source px → board)
X × 0.96. Centred parts (everything on the screen): Y = (y − 159) × 0.96 + 33.6. Build lines and the Roblox top bar are clones of
the Select A Mode board (same frame layout, same session id). The bottom card row is cut by the screen edge in the reference; on
the 16:9 board it runs to y 1080 under `List Mask (scroll area)`. Hidden Reference = the game view at y 33.6 (1920 × 1012.8).

## Layers (bottom → top)
- `Game View (Preview Only · blurred lobby, not UI)` 2286:2, locked = `art/game_view.png` (overlay squares filled from the gaps,
  every UI part, both cursors and the name plate painted out; `scripts/prep.py`)
- `Board Clip` 2286:7 = `Clip Mask (1920 × 1080)` + `Square Overlay (ui-resources · Checkerboard Texture Alt)` (clone of Select A
  Mode's 2203:45), re-phased to this frame (`scripts/fit_lattice.py`: 11.01°, pitch 41.74 src → TILE 0.44523, Square Grid corner at
  board (−61.63, −493.42)), and a new measured fade: the overlay's iso-lines run y − 0.22 x = const and the strength is curved
  (`scripts/alpha_probe.py`: 0 % top-right → 33 % bottom-left, 11 stops) — one GRADIENT_LINEAR with 11 stops on `Colour`.
- `Your Party` 2287:21: `Header` [Title "YOUR PARTY" Luckiest Guy 43.9 + drop shadow, `Divider (dashed)` = one vector with the 9
  measured dashes (#00051B 22 %, 7.2 px)], `Leader Card (you · party leader)` [Card (navy #01041A quad, drop shadow 1/5 r6 30 %),
  `Dots (ui-resources)` (alpha-gradient mask + tiled dots), Avatar (placeholder · reference crop), Display Name "night" Luckiest Guy
  33.4, `Device Icon (PC)` (3 vectors), Username "@nightycode" Montserrat ExtraBold 15.6 #7C8291], `Empty Slots` [Party Slot 2–4
  (empty): navy 30 % quads, edges fitted on the reference]
- `Top Row` 2287:45: `Search Box` (clone of the Inventory · Emotes dark tab 2170:137: Plate, Dots, Placeholder "SEARCH"),
  `Filter Tabs` [`Tab · All (selected)` (white tab clone 2170:155, + soft shadow), `Tab · Friends` (dark tab clone)],
  `Close Button` (clone of Select A Mode's 2203:85, rescaled to 95.1 wide)
- `Build Info` 2286:8 (clone of 2203:102 — the same three lines and session id as that frame)
- `Player List (scroll)` 2288:183: `List Mask (scroll area)` + 15 `Player Card · <name>` groups, 3 columns 290.88 apart, rows
  166.56 apart. Each: Card (quad TL (0, 10.66) TR (275.4, −1.34) BR (261.7, 147.84) BL (0, 151.2) from the card origin
  (711.36 + 290.88 c, 301.44 + 166.56 r)), `Dots (ui-resources)`, Avatar, Display Name (Luckiest Guy 26.38), Username
  (Montserrat ExtraBold 12.02, #7C8291), `Invite Button` [Rim #3EC7FD, Face #2B9DD7, Label "INVITE" Luckiest Guy 25.36 with a
  2.2 px #0B3A66 outside stroke]
- `Scroll Bar` 2288:184 (navy 27 %, 8.7 × 110.4)
- `Roblox Top Bar (core UI, not ours)` (clone of 2203:106)
- `Reference (hidden · game view at 0.96, centred band y 33.6)` 2286:30, hidden + locked = `art/reference.png`

Counts: 56 live texts, 79 vectors, 48 rectangles, 68 groups, 0 components (2 frames inside the cloned top bar's chat icon).
Names keep the game's natural case ("night", "WoaBroHello", "Buildermen"…): Luckiest Guy's lowercase gives exactly the
reference's mixed glyphs (`work/namecheck.png`). Text was fitted by measured glyph boxes: one size per role (median of the
width fits), each text placed by its box's top-left. Width errors: names ≤ 3.8 px, usernames ≤ 8.6 px (Montserrat's digits are
narrower than the game's Gotham-like font: @Falco202239, @georga123zxc).

## Placeholders
Player names, usernames and avatars are the other game's (kept as in the screenshot). Avatars = reference crops with a navy
matte (`art/avatar_*.png`); M4lakuu's avatar is empty in the reference (not loaded), so its layer is a transparent image.

## ui-resources.com textures (credit — the site states no licence)
| Layer | ui-resources item | Creator | File | Prepared |
|---|---|---|---|---|
| Card dots (leader + 15 cards) | id 17 "Halftone" | **Niki** | `ui_textures/dl/17/a.png` | tinted (70, 92, 160) → `art/tex_dots_card.png`; TILE 0.661 (rows 11.9 px = the reference's), 42 % layer opacity, faded up by an alpha-gradient mask from mid-card |
| Search / tab dots | id 17 "Halftone" | **Niki** | (the Inventory · Emotes tab image, via the cloned tabs) | as on that board |
| Square overlay | id 97 "Checkerboard Texture (Alt)" | not named | `ui_textures/checker_alt.png` (via the cloned group) | as on the Tasks board |

Downloaded this session while choosing (cdn.ui-resources.com, each in its own `ui_textures/dl/<id>/`), not used:
1–5 "Halftone" by **quelly**, 7 + 8 "Halftone" by **Lunifyy**, 13 "Halftone" by **amz**, 1111–1114 "Halftone effect" (not named),
334920866 "Halftones pattern" (not named), 658310082 "Halftone texture" (not named). Lattice survey: `scripts/tex_lattice.py`.
Known difference: the reference's card dots are a near-hex lattice (13 px along a row, rows 12.4 px apart, offset by half); no
downloaded dot texture has that lattice. Niki's (rows 18 / along-row 36, staggered) at 0.661 matches the row pitch, dot size and
density; its rows are sparser along the row, so the band reads a touch lighter (fixed with the opacity).

## How it maps onto InkShot's live party screen (PartyUI, nothing changed)
InkShot's live party screen is **PartyUI** (`StarterGui.UI.PartyScreen`, `Controllers.PartyController`, Figma InkShot 1761:1812;
memory party-ui-plan / party-ui-build; built in WIP 11-08, not published):
- YOUR PARTY title + dashed divider ↔ `Party.Header` (PARTY + the count pill).
- Leader card (avatar, name, @username) ↔ `Member1` {Card, Avatar, Crown, Name, Username}; InkShot marks the leader with the
  crown. The PC device icon has no PartyUI equivalent (a platform icon would be new).
- Three faded slots ↔ `Member2..4` (empty) — this game shows 4 places like InkShot's party of 4.
- SEARCH box ↔ `Search` {Panel, Icon, Box, Caret, Clear}; ALL / FRIENDS ↔ `Tabs` {All, Friends} (InkShot opens on FRIENDS;
  this frame has ALL selected).
- Player cards with a blue INVITE button ↔ PartyScreen's `Grid.CardTemplate` cards (corrected 2026-11-17 by the plan's code map:
  not `PartyRow`, which is the lobby row next to PLAY), whose tag sends `RequestPartyAction { Action = "Invite" }`; this game uses
  a 3-column grid with a button instead of a full-card tag.
- Thin scroll bar ↔ `Scrollbar`; red X ↔ PartyUI's `Back Button` (BACK).

## Files
`scripts/measure*.py` (boxes, card quads, tabs, slots, avatars), `scripts/dots.py` + `dots2.py` (card dot lattice),
`scripts/fit_lattice.py` (overlay lattice), `scripts/alpha_probe.py` (overlay fade), `scripts/tex_lattice.py` (texture lattices),
`scripts/namecheck.py`, `scripts/prep.py` (all art + `work/geom.json`; run `python3 -I scripts/prep.py`), `scripts/compare.py`
(render vs reference), `figma_render.png` (final render), `compare/side_by_side_final.png` (+ `_zoom`), `compare/sbs_*`.

## Check (2026-11-17)
Final render vs the reference (`compare/side_by_side_final.png`): mean abs difference 8.7 / 255 over the shared band; background
2.1–2.4; header 10, leader 9, slots 12, cards 14 (avatar crops, dot lattice), top row 18 (the name plate behind SEARCH, not UI).
Title, divider, cards, names, usernames, INVITE buttons, tabs, close, overlay squares (phase checked) and build lines line up.
Fix pass after the first screenshot: card dots 35 → 42 %, soft shadow under the ALL tab, the PC icon frame turned into a group.
