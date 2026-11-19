# TASKS screen board (daily / weekly quests) — Figma, 2026-11-16

Figma "Splatoon UI" `6bTQxv11dp3IMSu63qjgwm`, page InkShot `863:146`:
GROUP **"Tasks Screen" `2176:328`** at (-5088, -6045), 1920×1080, directly above "Inventory · Emotes" 2170:225.
Not in Studio. Built from the user's screenshot of another Roblox game (`ref_tasks.webp`, 2000×1301 video frame,
game view y 161..1212). Names, numbers and reward art are the other game's placeholders.

## Mapping
x' = x × 0.96, y' = (y − 161) × 1010/1051 + 35 (game view as a centred 1920×1010 band, like the sibling boards).
Exceptions: Roblox Top Bar top-anchored at (16, 12); Build Info bottom-anchored (y' = 1080 − (1212 − y) × 0.96).
Text sizes were fitted to the measured glyph boxes (`text_boxes.json`), letter spacing matched to the measured width.

## Layers (bottom → top)
- Screen Mask (mask) · Game View (Preview Only · blurred lobby, not UI), locked = `art/game_view.png`
  (the reference with every UI part, the world name plate, the cursor and the square overlay removed; `scripts/game_view.py`)
- Square Overlay (ui-resources): Square Grid mask (TILE 0.4452 → 20 px squares, 40.07 px pitch, rotated 11°, phase-matched
  to the screenshot) + Colour rect (white, 32 % at the bottom-left → 0 at the top-right, measured)
- Tasks Panel: Panel (#303034 60 %), Grain (4 %), Task List (scroll) [List Mask, Scrolled-Out Row (edges), Weekly Timer
  (time to reset) "5 DAYS 8 HOURS", Task Card · Weekly (selected) yellow outline, Divider (dashed), Daily Header (DAILY +
  Refresh Button), Daily Task 1 (hover, white outline), Daily Task 2, Daily Task 3 (scrolled, mostly hidden)], TASKS Banner
  (shape, Stripes mask + texture, Title)
- Each Task Card: Card Frame, Card Body, Stopwatch Icon, Task, Count, Progress Bar (Track, Fill), Reward 1 · Gems
  (placeholder: Tile, Crystal, Amount), Reward 2 · XP (placeholder: Tile, XP Book, Amount)
- Weekly Card (selected task details): Panel, Grain, Task Title "Win 15 Rounds", Divider, Task, Count, Progress Bar,
  Skip Task Button, WEEKLY Banner (Title, Time Left "128:22:46")
- Close Button (Rim, Face, X) · Build Info (clone of Pick A Map's) · Roblox Top Bar (clone of Weapon Loadout's)
- Reference (hidden, locked) = `art/reference.png`
Counts: 30 live texts (Titan One; Build Info Montserrat), 161 vectors, 54 groups, 1 frame (inside the cloned top bar).

## Textures (ui-resources.com; the site states no licence, so credit the creators)
| Layer | ui-resources item | File | Prepared |
|---|---|---|---|
| Square Grid (overlay) | id 97 "Checkerboard Texture (Alt)", "Alternative checkerboard pattern" (no author listed) | `reference/ui_textures/checker_alt.png` | every other 45 px cell-row kept, painted white → `art/tex_square_grid.png` (`scripts/tex2.swift grid`) |
| Stripes (both banners) | id 1129 "Lines texture" (no author listed) | `reference/ui_textures/dl/1129/a.png` | 844×844 stripe block cropped → `art/tex_banner_stripes.png`; 20 %, rotated so the bands run "\" at 22° |
| Grain (both panels) | id 146164592 "Scratch texture", "provided Scratch texture" (no author listed) | `reference/ui_textures/dl/146164592/a.png` | luminance → white alpha → `art/tex_grain.png`; TILE 0.75, 4 % |
Candidates downloaded but not used (each in `reference/ui_textures/dl/<id>/`): 1022 Random Square Effect (BuddingAmethyst;
squares but random sizes), 1209/1210 (Akie), 1211 (stuxfian), 308498969, 546447293, 797578096, 852377318 (grids),
67/68/69 waves (Sinister), 93/94 (Terry), 95 (Spatic), 423383799 (spatic), 1044 dirt (Kek), 481097356 swirl,
521843805 wave, 526564233 waves.

## How it maps onto InkShot's quests (nothing wired)
- 128:22:46 = 5 days 8 hours, so the top card is the **selected weekly task** and the right card is its detail view.
  InkShot already has weekly quests (QuestService: 3 per player per week, reset Monday 00:00 UTC, TAB panel; memory
  quests-plan). The weekly list + "time to reset" timer = QuestWeek's countdown; Task / Count / Progress Bar = a quest's
  progress; rewards = InkShot's coin payout (gems / XP art here are placeholders).
- SKIP TASK = the Shop's "Quest Reroll" consumable ("Swaps a weekly quest", QuestReroll ×5 in ShopCatalog.Offers).
- DAILY section, Refresh and the per-row 8:22:47 timers have no InkShot system yet (no daily quests).
- The Figma "New Beginnings" tracker (group 2069:38) is the in-match HUD checklist; this board is the full menu page.

## Check
`compare/side_by_side_v2.png` (reference above, Figma below) and `figma_render.png`. Known differences: Titan One
instead of the reference's unicase font ("Weekly" set as WEEKLY to read like it), straight banner stripes (reference
bands curve), simplified stopwatch / reward art, Build Info and top bar anchored to the screen edges like the siblings.
