# Match HUD states (3 boards) → Figma NewInkShot

2026-11-18. The user sent three more frames of the same Roblox game's tutorial match ("now do this"; the series rule:
ui-resources.com textures, build on the "InkShotNew" page = **NewInkShot 2214:918**).

- `ref_1_playing_hit.webp` (2:32) — normal first-person match HUD, aiming down sights, hit on an enemy.
- `ref_2_round_won_flash.webp` (3:11) — the ROUND WON moment with the green edge flash and light streaks.
- `ref_3_achievement_quest.webp` (4:08) — out of the match: quest card + ACHIEVEMENT UNLOCKED toast.

All three are 2000×1301 video frames, game view y 137..1189.

## Figma

File "Splatoon UI" `6bTQxv11dp3IMSu63qjgwm`, page NewInkShot `2214:918`.
GROUP **"Match HUD States (3 boards · Playing / Round Won / Achievement)" `2341:533`** at (5098, 4166), 5960 × 1080,
right of Profile · Badges `2294:404` (x 938..4898). Space x 5098..11058, y 4166..5246 is taken.

| Board | id | x | What changed from the copied parts |
|---|---|---|---|
| 1 Playing (hit + damage 108) | `2341:2` | 5098 | Match Bar: only L4 won (L3 back to a navy slot), timer 1:23, blue player alive (cyan border + avatar, skull hidden); Crosshair: Reticle + Ammo Arc hidden (aiming down sights), new **Hit Marker** (4 kite spikes); **Damage Number · 108 (pink)**; Health Bar shown, 208, fill #21F997, new **Overheal (over 200)** (blue strip in a fill-shaped mask, resize "Overheal Fill") and **Dot Texture**; ammo 13 / slot 1 13 |
| 2 Round Won (green flash) | `2341:179` | 7118 | Match Bar: L2 won too (3 red points), timer 2.2, red player health 43 %; Ammo Arc **Loaded (4) / Spent (21)** (spent = #071019 @ 70 %); Hit Marker; **Damage Number · 180 (gold)**; Elimination Callout + **Slash Lines** (4 pink tapered lines behind the tag), callout opacity 72 % (fading in in the frame); ammo 4; **Round Won Flash** = Edge Glow (radial green #1ED769 0→60 % from r 0.78 to the corners) + Speed Lines (ui-resources Kek, 10 %) + Light Streaks (10 tapered white beams, blur 1.5 + glow) |
| 3 Achievement + Quest | `2341:356` | 9138 | Match HUD removed; copies of the MVP board's **Quest Progress** + **Achievement Toast**; quest name / count switched to **Luckiest Guy** (the frame's "GeT 15 wins" glyphs) and fitted; toast dots = ui-resources halftone in the bottom band only |

Every board: `Board Clip` (the old "Screen Mask", isMask, 1920×1080), locked `Game View (Preview Only, not UI)`,
hidden locked `Reference` on top (1920×1010, top-aligned, like the 11-15 boards). Plain groups, live text, 0 components.

**Z-order on board 2:** Game View → Kill Feed → Build Info → Round Won Flash → everything else. In the frame the flash
tints the kill feed (yellow pill reads green) and the build lines, but not LEVEL, the score bar, the weapon slots or the
tutorial — so those sit above the flash. The kill feed is still the normal yellow pill underneath.

**Copied (not redrawn), originals untouched:** whole board = clone of InkShot "Tutorial Gameplay HUD · Round Won"
`2116:41` (×3); Quest Progress `2119:79` + Achievement Toast `2119:106` from "Round End MVP Winner" `2119:108`;
board 2's Hit Marker / Damage Number = clones of board 1's.

## Mapping (same as the 11-15 boards)
X = x × 0.96; top HUD Y = (y − 137) × 0.96; centre Y = 540 + (y − 662.5) × 0.96; bottom Y = 1080 − (1188 − y) × 0.96.
The copied parts already sat at these frames' positions (same video). Full-screen effects (flash, streaks) use the
stretched Game View mapping Y = (y − 137) × 1080/1052.

## Art (art/) and scripts (scripts/)
- `reference_N.png` — Reference fills; `game_view_N.png` — preview backgrounds: HUD boxes (`scripts/boxes.py`) + cursors
  painted out (`scripts/img.py` inpaint), stretched to 1920×1080, Gaussian blur 5 (the 11-15 boards' blur).
- Board 2's background also has the streaks painted out (`streak_mask_2.png`, `scripts/streak_lines.py`) and a mild
  de-flash with the same radial model as the Edge Glow (`prep.py … '{"G":[30,215,105],"radial":[0.6,0.78,1.0]}'`),
  so Game View + Edge Glow ≈ the frame. Hide the flash and the background still has some green in the corners.
- `scripts/compare.py` — render vs reference remapped to the board anchors. Renders + comparisons: `figma/`.
- Run Python that reads the downloads with `python3 -I`.

## Check (Figma render vs frame, mean abs diff / 255)
Board 1 14.3, board 2 17.3, board 3 12.3 (most of it is the blurred preview world and the seams of the anchor remap;
HUD parts line up within ~2 px). Fixed after the first render: flash too weak (kill feed not green enough) → 45 → 60 %;
streaks too hard → softer + blur; Kek lines too busy → 22 → 10 %; callout too solid → 72 %; quest text Titan One →
Luckiest Guy; toast dots covered the whole panel → bottom band; spikes wider; 108 a little bigger; health fill colour.
Known differences: WON's moving shine (the frame catches a highlight on W/N) isn't drawn; the left big streak is a
sharper beam than the frame's soft glow; damage-number font = Luckiest Guy (close, not exact).

## ui-resources textures (credited; the site states no licence)
| id | Title | Creator | Used on |
|---|---|---|---|
| 1081 | Speedline effect | Kek | board 2 Round Won Flash › Speed Lines (10 %) |
| 1129 | Lines texture | not named | boards 1–2 Match Bar › Slot Texture (8 %, turned 22°, masked to the slot shapes) |
| 17 | Halftone (Niki_Dots2) | Niki | board 1 Health Bar › Dot Texture (TILE 0.28, green fade) |
| 20 | Halftone | Sinister | board 3 Achievement Toast › Dots (bottom 47 % crop, navy fade) |
| 71, 516988327, 1056, 1057 | Rays / Blurry rays / Lights effect ×2 | ?? / not named / Kek | candidates only (new downloads) |

## How these states map onto InkShot's live match HUD (nothing changed in Studio)
- Score bar (9 round points, players, timer) ↔ FinalV4's top bar (Timer + Points splats in GameplayShowcase `2214:2339`); InkShot shows team points, not rounds won — the round-point bar is new.
- Damage numbers ↔ CombatTextScreen "Pop" (Fredoka One; white body / yellow headshot / red elimination). This game: pink body hit (108), gold big hit (180).
- Hit marker spikes ↔ CrosshairRig hit ticks (NewCrossHair in the showcase). Ammo arc ↔ InkShot's horizontal ink gauge.
- Kill feed pill (top right) ↔ InkShot's KillFeed (bottom left) + the Announce band ("DOUBLE SPLAT"); ELIMINATED / Liam ↔ the Figma-only Eliminated Player callout (GameplayPolishing `2145:62`).
- ROUND WON + green flash + streaks: new — InkShot's round end is the MVP → judging bars → top-5 show.
- Health 208 + overheal: new (the showcase has no HP bar).
- Quest card ↔ QuestService weekly quests / the Figma-only quest tracker (`2069:38`); ACHIEVEMENT UNLOCKED ↔ closest live thing is the Quest Completed banner (QuestToast); InkShot has no achievements.
- Tutorial Progress: new (InkShot has no tutorial steps).

## Weapon panel · out of ammo (2026-11-18, later)
The user sent a 4th frame (`ref_4_weapon_panel_empty.webp`, 2:33 — the rifle emptied) and asked: "Now create the frame on
the bottom right consisting of the Assault Rifle". Built as its own piece, not a full board:
GROUP **"Weapon Panel · Assault Rifle (out of ammo)" `2350:44`** on NewInkShot at (11258, 4981), 580 × 250, right of the
Match HUD States group, at the height of the boards' weapon row. Piece origin = board point (1320, 815), so every layer
keeps its board offset (add (1320, 815) to drop it back into a 1920 × 1080 board).
- `Clip (580 × 250)` mask, locked `Game View (Preview Only, not UI)` (panel painted out, blur 5; `scripts/prep_panel.py`),
  hidden locked `Reference` on top (`art/panel4_reference.png`).
- `Weapon Panel` = clone of board 1's panel `2341:136`: Ammo Count "0" in pink #F43476 (renamed "Ammo Count (empty = pink)");
  Slot 1 "(selected · out of ammo)": `Card (loaded state)` hidden, new `Card (empty state)` (dark see-through gradient that also
  covers the white border), White Frame glow off, Weapon Icon greyed (image filters saturation −1 / exposure +0.6, layer blur 7,
  55 %), slot count "0"; Quick Utility plate now slanted (`Panel (slanted)`, as in the frame).
- To show the loaded state again: hide `Card (empty state)`, show `Card (loaded state)`, reset the icon's filters / blur /
  opacity, turn the White Frame glow back on, ammo text white.
- Render vs frame: 15.0 mean diff (panel area 16.8); `figma/piece_weapon_panel_empty.png`, `figma/compare_piece_weapon_panel_empty.png`.
  The frame is motion-blurred; the selection bracket stays the copied slab (the frame's is a thinner "]").
- Other things in this frame not built (not asked): health 180 with a red just-lost chunk at the bar's end, a white "180" damage number.

## Health bar · 180 with the red chunk (2026-11-18, later)
The user: "Now do the health bar with the red chunk" (same 4th frame). Piece GROUP **"Health Bar · 180 (damage chunk)" `2353:22`**
on NewInkShot at (12038, 5056), 420 × 160, right of the weapon-panel piece. Origin = board point (30, 890).
- `Clip (420 × 160)`, locked preview background (`art/health4_game_view.png`, `scripts/prep_health.py`), hidden locked `Reference`.
- `Health Bar` = clone of board 1's bar `2341:132`: value "180" fitted to the frame (Luckiest Guy 42.6, ink 337–405 × 908–939);
  Overheal hidden ("— off at 180"); new **`Damage Chunk (180 / 200)`** above the Dot Texture = Fill Shape (mask) + `Lost (red · resize
  from the left)` #F83F54 (board x 387.6 → fill end 403), `Lost Flash (white · last hit)` #FFF2F2 (375.4–387.6), `Edge Line (blue)` (373–375.4).
  The chunk boxes just cover the green fill's end, so moving / resizing them changes the HP shown.
- Board 1's "208" refitted the same way (it was a little small): Luckiest Guy 43.2, ink 333–406 × 915–947.
- Render vs frame 25.3 mean diff: the frame has a red damage tint over the whole screen (green reads (85,222,104) instead of
  (33,249,151), the outline dark red); that tint is a screen effect and isn't drawn. The frame's bar end is also a few px taller and
  the number 7 px higher than in frame 1 — it looks mid-"hit pop"; the piece keeps the bar's normal shape.
  Renders: `figma/piece_health_180.png`, `figma/compare_piece_health_180.png`.

## Kill feed → Luckiest Guy (2026-11-18, later)
The user (screenshot of the board): "Within the MatchHUD where my image is please change the font where the kill feed is to
Luckiest Guy". That board is **GameplayShowcase `2214:2339`** on NewInkShot (it now also holds the user's Health Bar
`2352:83`, Weapon Panel `2352:101` and Announcement `2352:156`). Kill Feed `2214:2466`:
- Kill 4 was already Luckiest Guy (the user's edit) — left as it is and used as the model.
- Kill 1–3: Attacker / Victim text Nunito ExtraBold (Kill 2's LiamBorn: ExtraBold Italic) → **Luckiest Guy Regular**, same sizes,
  same colours, live text. Each name's cap middle sits 1.4 px below its pill's middle like Kill 4, the » arrow moves with it;
  each row keeps its own name → arrow → name gaps and right padding.
- Kill 2's pill grew 10.6 px (Strip, Gloss and the row frame) because "BOT_JEAMS" is wider in Luckiest Guy; Kill 1 / 3 widths
  changed < 0.3 px and were left. Widest row 289.9 px, inside the 301 px Kill Feed frame.
- Before / after renders: `figma/killfeed/before.png`, `figma/killfeed/after.png`.
