# NEWS screen boards (Figma) — 2026-11-16

The user sent three 2000×1301 video frames of another Roblox game's NEWS screen (same game as Pick A Map, the Gameplay HUD,
Round End, loadout, inventory and tasks boards) and said "Now do this one. Use this website to get textures:
https://ui-resources.com/". Frames: `ref_1_release_day.webp`, `ref_2_whats_new.webp`, `ref_3_balance_changes.webp`.

## Where it is
Figma "Splatoon UI" (6bTQxv11dp3IMSu63qjgwm) › InkShot (863:146): GROUP **"News" 2171:428** (5960×1080), holding three
1920×1080 boards 100 px apart. Built at (-2068, -6300); someone (the user) moved board 1 to (-401, -7963) mid-build, so the
group now sits at (-401, -7963), above the Weapon Loadout / Rocket Launcher cluster.

| Board | Group id | Article y | Scroll thumb y |
|---|---|---|---|
| News · 1 Release Day | 2168:96 | 0 | 214.1 |
| News · 2 What's New | 2171:38 | −738.2 | 396.5 |
| News · 3 Balance Changes | 2171:233 | −1709.8 | 636.5 |

**Choice:** the closest match to the user's long Shop v2 page is one 1920×1080 board with a tall scrolling article, so each
board is the same build: a plain clip frame `Article Scroll` (1139.5×771.8) holding the full `Article` frame (1139.5×3123,
all three sections). Boards 2 and 3 are clones of board 1 with the Article moved up to that frame's scroll point and the
thumb moved. To scroll a board, move its `Article` frame's y. Each board has its own hidden, locked Reference.

Board top level (bottom → top): Screen Mask (mask) · Game View (Preview Only, not UI) [locked] · Halftone Overlay ·
Title "NEWS" · Close Button (Border, Face, Label) · Post List (Post · Release Day (selected): Outline, Card Art [Picture
Mask, Picture, Tint, Stripe, Band], Version, Title; Post · Closed Beta: Card Art [Card Shape mask, Base, Sunburst, Ray Fade,
Stripe, Band], Version, Title) · Divider · Article Scroll › Article · Scroll Bar (Track hidden, Thumb) · Roblox Top Bar +
Build Info (clones of the Round Won board's 2124:38 / 2118:121; Session Id set to this frame's) · Reference [hidden, locked].

Article sections:
- **Section · Release Day**: Banner (Banner Picture, Corner Fold), Post Title, Post Meta, Divider (dashed LINE), Heading
  "WELCOME TO DECKED OUT", Body, Divider.
- **Section · What's New**: Heading, Weapon Cards › Card · Assault Rifle / Sniper / Axe / Rocket Launcher / (empty in the
  frame). Each card: Card Art (Card Shape mask, Top Fill gradient, Diamond Pattern, Band Stripe, Band, Band Dots), Render,
  Name, Description.
- **Section · Balance Changes**: Divider, Heading, Balance Cards › Balance · Assault Rifle (buff) / Sniper (nerf) / Hand
  Gun (tweak): Body quad, Header quad + colour glow, Title, Tag, Render, Divider, Stat · X groups (Label, Old, New; new is
  green #55F08F for a buff, pink #EE4E86 for a nerf), Note on the hand gun. Then Divider, Heading "NEW SKINS", Skin Cards ›
  Skin · Pink (empty in the frame, render hidden) / Blue / Green.

585 nodes, 150 live texts, 0 components/instances. Board 1's Closed Beta card is in its hover state (×1.045, renamed
"Post · Closed Beta (hover · ×1.045)") because the cursor sits on it in that frame; boards 2/3 show it at rest.

Fonts: Luckiest Guy (every game label; mixed-case names give the reference's "Sniper"/"Axe" look), Montserrat Bold (date),
Montserrat SemiBold (body, descriptions; build lines from the clone).

## Mapping
Game view y 161..1212 of the 2000×1301 frame. X = x×0.96, Y = (y−161)×0.96+35.5 for everything (the Reference rect sits at
y 35.5, 1920×1009). Article-local: x' = (x−641)×0.96, y' = (y + scroll − 348)×0.96 with scroll 0 / 769 / 1781 reference px.
Scroll 769 comes from the dashed line seen in frames 1 and 2; frames 2 and 3 share no content, so 1781 comes from the scroll
thumb (thumb tops 347 / 537 / 787, 200 tall, track 347..1152 → 4.05 content px per thumb px, content ≈ 3253 px). The article
is that tall, so ~490 px below the New Skins row are empty: the frames never show that part.
Build Info / top bar are the siblings' clones at their board positions (bottom-anchored), so they sit ~35 px off the
Reference, as on the sibling boards.

## Textures from ui-resources.com (the site states no licence — credit the creators)
Downloaded 2026-11-16 from cdn.ui-resources.com (normal download), each in its own folder `reference/ui_textures/dl/<id>/a.<ext>`;
white copies for Figma in `art/` (originals untouched):

| Used on | ui-resources item | Creator | id | File |
|---|---|---|---|---|
| Every weapon / skin card › "Diamond Pattern" — TILE 0.09, rotated 45°, white 30 % (AR 55 %) | "Checkerboard Texture" | not named on the site | 96 | `art/tex_checker_white.png` |
| Post · Closed Beta › "Sunburst" — white 24 % | "Sunburst" (Effects / Sunbursts) | **stuxfian** | 46 | `art/tex_sunburst_white.png` |
| Board › "Halftone Overlay" — 3400² centred bottom-left, 26 % | "Halftone" (VNSHalftonesquares) | **VNS** | 27 | `art/tex_halftone_squares.png` |
| Weapon card bands › "Band Dots" — white 22 % | "Halftone" | **Sinister** | 20 | `art/tex_halftone_dots.png` |

Also downloaded while choosing (not used): 42 Sunburst (sinister), 33 Sunburst (osky), 29 Halftone dots (VNS).
Catalog snapshot used: `reference/weapon_loadout_screen/work/catalog.json` (sibling's, same day).

## Placeholders
- Banner + Release Day card picture = crops of frame 1's island key art (`art/banner_island.jpg`, `art/card_release_pic.jpg`).
- Renders = InkShot's own (InkAK, InkSniper, InkRPG, InkPistol, InkBurstRifle from reference/deathscreen_final/preview/art/guns);
  the Axe is a cut-out from frame 2 (`art/axe_cutout.png`). Skin renders stand in for the reference's gold blade / candy launcher.
- Game View = the three frames merged with the UI masked out, holes filled and blurred (`art/game_view_backdrop.jpg`).
- All copy (DECKED OUT, dates, versions, stats, descriptions, build lines) is the reference game's.

## Differences from the frames (on purpose)
- Assault Rifle / Sniper cards have their top fill; in frame 2 their tops are not drawn yet (cards still animating in).
- "ROCKET LAUNCHER" and "ASSAULT RIFLE" fit inside their cards; the reference cuts them off.
- The skins row keeps the reference's columns 2–4 (column 1 is empty in frame 3, probably not drawn yet).
- Band lightning shapes are drawn, not traced.

## How it maps onto InkShot's live Update List
InkShot already has an Update List / news screen LIVE in WIP (memory update-list-plan / update-list-build): top-bar entry,
pages from an UpdateLog script, auto-open once per update. This design is the same idea: the left Post List = the list of
update entries (version + title, selected outline), the article = one entry's page (hero picture, title, date · version,
then sections). The What's New / Balance Changes / New Skins blocks would be new section kinds for UpdateLog entries
(weapon cards; old → new stat rows coloured by buff/nerf; skin cards). Nothing was changed in Studio.

## Check
`figma_news_boards.png` = final render of the group; `compare_board1/2/3.png` = render (top) over the reference (bottom).
Headings, cards, stat rows, dividers and thumbs land within a few px of the frames.

Scripts: `scripts/prep.py` (backdrop merge, reference crops, banner/card crops, axe cut-out, white texture copies).
Run with `python3 -I` (it adds the user-site path for PIL/numpy/scipy itself).
