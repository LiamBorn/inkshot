# PROFILE · BADGES boards (Figma) — 2026-11-17

Figma "Splatoon UI" (`6bTQxv11dp3IMSu63qjgwm`), page **NewInkShot** (`2214:918`, the user calls it "InkShotNew"):
GROUP **"Profile · Badges (2 boards)" `2294:404`** at (938, 4166), 3960 × 1080 — directly below Select A Mode
(`2242:3129`, 938, 2846). Inside:
- **"Profile · 1 Top (scroll 0)" `2291:601`** — 1920 × 1080 at (938, 4166), matches `ref_1_profile_top.webp`
- **"Profile · 2 Badges (scrolled · frame 2)" `2294:2`** — 1920 × 1080 at (2978, 4166), a copy scrolled to `ref_2_badges_scrolled.webp`

Not in Studio. The references are 2000×1301 video frames of another Roblox game (the same game as the Pick A Map, Round End,
Weapon Loadout, Inventory, Tasks, News and Select A Mode boards). Game view y 161..1212. The "NIGHT 1 ✓ @nightyc" plate and the
"GUNS" sign behind the panel are world objects, not UI: they were painted out of the background and not built.

## Mapping (frame px → board)
x' = x × 0.96; y' = (y − 161) × 0.96 + 35.52, the same as the Select A Mode board (both equal 0.96·y − 119.04).
The column (panel) is x 592..1412 → board 568.32..1355.52 (787.2 wide), centred on the screen.

## Scrolling (how to scroll a board)
`Scroll Area (clips · panel column)` is a plain clip frame, full board height (0..1080). Inside it, `Scroll Content` is
787.2 × 2897.3. **Move Scroll Content's Y to scroll**: 35.52 = top (board 1), −1264.8 = frame 2 (board 2).
- Frame 2's offset came from the frames' scroll thumb: thumb 366 px long in a 1051 px track = content 3018 px. The thumb moved
  470 px → 1350 px of content, which is 9 rows (row pitch 150.5 px) = 1354.5 px. The rows of frame 2 then land within 0.5 px
  (COMEBACK KING title y 193 in frame 2 = 945 + 4 × 150.5 − 1354.5).
- So the list has **15 badges**: VICTORY, FIRST BLOOD, **2 rows the frames never show**, COMEBACK KING, CLUTCH FINISH, CLOSE
  CALL, DECKED OUT, ???, COLLECTOR BEGINS, GROWING COLLECTION, **4 more unseen rows**. That also explains "20 %" = 3 / 15 done
  (so one unseen badge is complete; which one is unknown). Unseen rows are named "unseen (placeholder · not in either frame)",
  text "BADGE NAME / Not shown in either frame / 0/1". Only slivers of them show, in the board's extra top / bottom band.
- Scroll bar (page-level, not in the scroll frame): Track x 1356.48 (10.56 wide, white 10 %), Thumb 402.6 long (= 1080² / 2897.3);
  board 1 Thumb y 0, board 2 Thumb y 484.7 (frame 2's thumb maps to 486.7; it is shorter there because the frame is shorter).

## Layers (bottom → top, each board)
- **Board Clip** (group; `Board Clip Mask (1920 × 1080)` is its mask, so the board group is exactly 1920 × 1080, import-ready)
  - Game View (Preview Only · blurred lobby, not UI), locked = `art/game_view.png` (UI, world plate, cursors and the overlay squares
    painted out; the panel's darkening undone first; the column is a blurred fill)
  - Square Overlay (ui-resources · Checkerboard Texture Alt) = clone of Select A Mode's `2203:45` (same lattice: fit 10.99°,
    pitch 41.69; mask nudged −2.42 / −0.79 to this frame's phase, `scripts/fit_lattice.py`)
  - Scroll Area › Scroll Content:
    - Panel (dark · fades in under the header): #000013, 0 % above y 169 → 34.5 % from y 505 (measured: no darkening behind the
      header in frame 1, 0.66–0.70 below), Panel Grain (Scratch texture, TILE, 4 %)
    - Header: Avatar (placeholder · reference cut-out), Player Name "NIGHT" (Luckiest Guy, black 3 px outside stroke + shadow),
      Handle "(@nightycode)" (Rubik Bold, grey 42 %), Level "LEVEL 1" (Luckiest Guy, dark outline), Level Bar (track + hidden
      Level Fill at 25 %)
    - Stats: Stat · Trophies (traced Cup with the handles and star as real holes, even-odd + orange glow; Count "1"),
      Stat · Blue "7" (blue outline), Stat · Pink "5" (pink outline), Equipped Weapons (Assault Rifle / Pistol / Bat: Tile,
      Bottom Strip, Weapon Picture = the Weapon Loadout board's rifle / pistol / bat images, FIT)
    - Perk Cards: Card · Endurance / Shield Boost (selected, green + glow) / Heavy Chambers / Rapid Fire / Fast Hands. Each =
      Frame, Body, Stripes (ui-resources · Lines), Diamonds (ui-resources · VNS halftone squares), Bottom Band, Name Strip
      (trapezoid), Name (Luckiest Guy), Icon (placeholder · reference cut-out), Caption Box, Caption (Rubik Bold 9.71,
      centred; wraps 2 / 1 / 1 / 1 / 3 lines like the frame)
    - Tabs: Tab · Badges (active: white plate, grey Niki dots masked to the plate, navy label) and Tab · Replays (dark 50 % plate,
      dark dots, white label)
    - Total Progress: Label "TOTAL PROGRESS", Percent "20%", Progress Bar (mask + Track + Fill (20 %))
    - Badge List (15 badges · 3 done = 20 %): Badge Row 01..15. Each = Plate (slanted quad), Dots (ui-resources · Sinister
      halftone), Badge Icon (octagon Frame cyan→teal, Face, Picture (placeholder icon)), Title (Luckiest Guy), Description
      (Rubik Bold #9A9BAA), Count (right-aligned), Progress Bar (quad mask + Track + Fill). **Change progress by resizing Fill**
      (VICTORY / FIRST BLOOD 100 %, COLLECTOR BEGINS 70 %, GROWING COLLECTION 14 %, others hidden "Fill (0 %)").
  - Scroll Bar (Track, Thumb), Close Button (clone of Select A Mode's `2203:85`, rescaled to 89.3 wide),
    Roblox Top Bar (core UI, not ours) (clone of `2203:106`), Build Info (clone of `2203:102`, this frame's lines refitted)
- Reference (hidden, locked) = `art/reference_1.png` / `art/reference_2.png` (game view at 0.96, y 35.52)

Per board: 70 live texts, 0 components, 3 frames (Scroll Area, Scroll Content, the top bar's Chat Icon), 40 image fills (no image
of the whole UI; the only full-screen images are the painted-out Game View and the hidden Reference).

## ui-resources.com textures (credit — the site states no licence)
All already in `../ui_textures/dl/<id>/` from earlier sessions (no new downloads this time; the catalog was re-fetched to
`../ui_textures/dl/catalog_20261117/a.json`, unchanged since 11-16).

| Layer | ui-resources item | Creator | Prepared |
|---|---|---|---|
| Perk card Stripes | id 102955468 "Lines" | not named | tiled 3×3 (seamless), turned 13° (45° → the cards' 58°), dark bands only, card-sized → `art/tex_card_stripes.png`, 17 % (12 % on green) |
| Perk card Diamonds | id 27 "Halftone" (VNS halftone squares) | **VNS** | turned 45°, centre crop ×1.5 → `art/tex_card_diamonds.png`, 30 % (22 % on green) |
| Tab dots (both tabs) | id 17 "Halftone" (Niki_Dots2) | **Niki** | dots grown 3 px, ×1.71, grey / black → `art/tex_tab_dots_grey.png`, `tex_tab_dots_dark.png`, masked to the slanted plates |
| Badge row bottom dots | id 20 "Halftone" | **Sinister** | 10 whole dot periods (230 px) from the middle, tiled (no seams), ×1.6, faded upward → `art/tex_row_dots_v2.png`, 13 % |
| Panel grain | id 146164592 "Scratch texture" | not named | the Weapon Loadout board's image (same hash), TILE 0.5, 4 % |
| Square overlay | id 97 "Checkerboard Texture (Alt)" | not named | via the cloned Select A Mode / Tasks overlay group |

## How it maps onto InkShot's live pieces (nothing changed)
- **Perk cards ↔ weapon passives** (`weapons-redesign-plan`: `PassiveConfig`, 21 passives unlocked at 10 / 50 / 150 kills,
  2 equipped per gun, combat effects LIVE through WeaponTuning). A card = one passive (name, icon, effect line); the green
  "selected" card = an equipped passive. This game shows a 5-card deck ("DECKED OUT: all 5 cards in your deck"); InkShot equips 2
  per gun, so a profile would show the equipped passives per weapon (or all unlocked ones), not 5.
- **Header ↔ Titles** (`titles-plan`: 24 looks, EquippedTitle in the profile, admin `title`). The "(@handle)" line under the
  name is where InkShot's equipped Title could go. The LEVEL / XP bar needs whatever level value the game uses (not checked here).
- **Badge rows ↔ the Round End MVP board's "ACHIEVEMENT UNLOCKED" toast** (InkShot page, `2119:108`): the toast is the in-match
  pop for one of these rows (same octagon icon + title + description look). InkShot has no badge / achievement system yet; the
  nearest live system is the weekly quests (QuestService, TAB panel). The Roblox "Win a match / Eliminate a player" badges would
  need a new service + schema field.
- Equipped Weapons tiles ↔ the loadout's three slots; the 1 / 7 / 5 stats are unlabelled in the frame (likely wins / kills / …).

## Check (2026-11-17)
`compare/b1fix_sbs.png`, `compare/b2final_*.png` (render left / top, frame right / bottom); final renders `figma_render_1.png`,
`figma_render_2.png`. Header, stats, cards, tabs, progress and every row line up (frame 2's rows within 1 px). Fixed after the
first screenshot: trophy handles + star are now holes, captions one size down ("Increases magazine size." on one line), handle
dimmer, row dots rebuilt without tile seams, row picture placeholders smaller + lighter.
Known differences: the board is taller than the frame (16:9 vs the frame's 1.9:1), so a sliver of the unseen rows shows at the
very top / bottom and the thumb is longer; the background behind the column is a blurred fill; perk icons and the avatar are
reference cut-outs (FAST HANDS loses its small white arrows, "+1" is faint); the octagon is regular (the frame's is slightly
irregular).

## Files
`scripts/measure*.py` (boxes, rows, thumb, panel darkening), `scripts/fit_lattice.py`, `scripts/prep.py` (art, textures, geometry →
`work/geom.json`; run `python3 -I scripts/prep.py`), `scripts/fix1.py` (trophy holes, row dots v2), `scripts/fill.py` +
`scripts/build1.js.tmpl` → `work/build1.js` (board 1 build), `scripts/compare.py`, `work/hashes.json` (Figma image hashes),
`crops/`, `compare/`.
