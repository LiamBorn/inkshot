# Inventory · Emotes board (Figma) — 2026-11-16

Figma "Splatoon UI" (6bTQxv11dp3IMSu63qjgwm), page InkShot (863:146):
GROUP **"Inventory · Emotes"** `2170:225`, 1920×1080 at (-5088, -4865), left of the "News · 1 Release Day" board
(2168:96) and in the same row as "Weapon Loadout" (2158:226). Not in Studio.

Reference: `ref_inventory_emotes.webp` (2000×1301 video frame of another Roblox game; game view y 161..1212).

## Mapping (source px → board)
X × 0.96. Top parts (header, tabs, close, Roblox bar): Y = (y − 161) × 0.96.
Centred parts (emote grid): Y = (y − 161) × 0.96 + 35.52. Bottom parts (item info, UNEQUIP, build lines):
Y = 1080 − (1212 − y) × 0.96. The hidden Reference is the game view at y 35.52 (1920×1009).

## Layers
Screen Mask (mask) · Game View (Preview Only, not UI; locked, room + avatar with the UI painted out) ·
Roblox Top Bar (clone of 2124:38, chat badge hidden) · Header (Title, Title Underline, Close Button: Rim / Plate / X) ·
Category Tabs (5 × Plate + Dots (masked texture) + Label; EMOTES selected = white plate, grey dots, navy label) ·
Emote Grid (Card 1 selected + equipped: Picture mask {Sky, Window, Silhouette, Floor, Floor Halftone, Name}, Inner Line,
Selection Frame, Equipped Badge {Badge, Check}; Cards 2–6 not owned: Plate, Silhouette, Floor, Name; Card 3 also
"6" / "7" backdrop text; Scroll Bar: Track, Thumb) · Item Info (Divider Top, Item Name, Item Description, Divider Bottom) ·
Unequip Button (Rim, Plate, Label) · Build Info (clone of the Round Won board's, session id set to this frame) ·
Reference (hidden, locked, on top).

Fonts: Luckiest Guy (title, tabs, card names, item name, UNEQUIP, close X), Rubik Bold for "the classic"
(the reference is a neutral bold sans; Rubik was the closest width of Fredoka / Rubik / Montserrat / Nunito / Baloo 2),
Montserrat SemiBold build lines.

Placeholders: emote pictures are traced silhouettes (scripts/prep.py → work/geom.json), the selected card's sky/window
is drawn art, the 6-7 card's "6 7" is text. The fifth card's name is unreadable in the frame → "FUNNY DANCE"
placeholder. Card names / emotes are the other game's (placeholders). "DEFAULT DANCE" on the selected card is clipped
at the left as in the reference (the text is wider than the card there).

## ui-resources.com textures (credit — the site states no licence)
| Used on | ui-resources item | Creator | File |
|---|---|---|---|
| Tab dots (all 5 tabs, TILE ×1.33; dark dots on the dark tabs, grey on EMOTES) | "Halftone" id 17 | **Niki** | `ui_textures/dl/17/a.png` (Niki_Dots2.png) |
| Selected card floor dot band | "Halftone" id 20 | **Sinister** | `ui_textures/dl/20/a.png` (halftone.png, downloaded by the weapon-loadout session) |

Also downloaded while choosing (not used): id 16 "Halftone" by Niki (Niki_Dots.png), id 1017 "Halftone Pattern" by
Draticl, id 29 "Halftone" by VNS (vnshalftonedots.webp). All from cdn.ui-resources.com, each in its own
`reference/ui_textures/dl/<id>/` folder. Recoloured copies for Figma: `art/tex_dots_dark.png`, `art/tex_dots_grey.png`,
`art/tex_halftone_white.png`.

## 2026-11-16 later — selection frame swapped (user's copy)
The user copied the UI into their own "Teleporting" board `2194:274` (Group 551 `2194:449`, sky background) and asked
to "remove the current Frame selects and replace it with" the loadout's selected thumbnail frame (their Teleporting
copy of the loadout, `2156:77`, Thumb 1 `2156:110`). In Card 1 `2194:489`: the white Selection Frame `2194:502` and
Inner Line `2194:501` are deleted; a copy of the loadout's `Selected Outline (RaritiesBackground)` is now `2196:38`
(Common / Uncommon / Rare / Epic hidden, Legendary #C58C3C visible, 3 px white OUTSIDE stroke), reshaped to the card's
box (the loadout outline's 6 corners scaled ×204.5/124, ×222.7/118, so the skew + top-right / bottom-left chamfers
match), and the Picture Mask `2194:491` + Sky are refitted 3.15 px inside it (like the loadout's Tile). The original
board `2170:225` still has the white frame.

Then "Switch the frames to the 1st image" (a screenshot of the loadout copy pointing at the plain Pistol / Bat
thumbnails): every emote card in the copy now uses the loadout's thumbnail look.
- Cards 2–6: dark Plate + jagged Floor deleted → `Tile` (rect, vertical gradient #FCFCFC → #C8C8CB, as Thumb 2 `2156:119`),
  `Picture Clip` (rect Mask + silhouette / 6-7 numbers), white `Bottom Strip` (slant 1.436/111 like the loadout, 30 px
  tall so the name fits), Name on the strip (no outline). Not owned = silhouette + name #8D909C, "6 7" #DCDDE2.
- Card 1 (selected): Sky, Window, Floor and the Floor Halftone texture deleted → `Tile` inside the Picture mask, white
  `Bottom Strip` with the selected rifle's proportions (18.5 % tall, slant 5.669/124), owned colour #2B3352 for the
  silhouette and the name; the name now fits inside the card (no longer clipped at the left).
- Silhouettes used to stop at the old floor line: their bottom points were pushed down behind the strips (legs
  extended); the small 6-7 figure was moved down 33.6 px instead.
- So in this copy the only ui-resources texture left is the tab dots (Niki) — the user restyled those tabs too.
  The original board `2170:225` is unchanged (dark cards, white frame, Sinister halftone band).

Then (reference `ref_inventory_killeffect.webp`, the same game's KILL EFFECT tab): "some placeholder frames that have no
items inside" + "any locked items/frames are blacked/transparented out". By then the user had deleted GRIDDY / FUNNY
DANCE / TREL-LA and filled row 2 with three RATDANCE copies.
- Row 2 copies → `Card 4/5/6 · Empty Slot (placeholder, locked)` (`2198:560`, `2198:546`, `2198:553`): Picture Clip +
  Name deleted, Tile + Bottom Strip kept.
- Locked = RATDANCE `2194:506`, 6-7 `2194:511` and the 3 empty slots: Tile opacity 0.3, Bottom Strip 0.6 (see-through),
  plus `Locked Shade (hide to unlock)` on top (black 72 %, `2203:38`–`2203:42`). Unlock = hide the shade, Tile / Strip
  back to 100 %. DEFAULT DANCE (owned, equipped) unchanged.

## Files
scripts/prep.py (game view, traces, textures; run `python3 -I scripts/prep.py`), scripts/build.js.tmpl (Figma build;
work/build.js = filled), scripts/compare.py (render vs reference), scripts/check_geom.py, figma_render.png (final render).
