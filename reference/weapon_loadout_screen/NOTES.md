# Weapon Loadout board (Figma) — 2026-11-16

The user sent a 2000×1301 video frame of another Roblox game's weapon loadout / armory screen (`ref_weapon_loadout.webp`,
same game and same video as Pick A Map, the Gameplay HUD boards and the Round End boards) and said "Now create this one.
Use this website to get textures: https://ui-resources.com/".

## Where it is
Figma "Splatoon UI" (6bTQxv11dp3IMSu63qjgwm) › InkShot (863:146): GROUP **"Weapon Loadout" 2158:226**, 1920×1080 at
(-331, -4487), above "Tutorial Gameplay HUD · Round Won" and left of "Gameplay HUD · Rocket Launcher" (the user moved
those boards to this cluster). Groups only; the one FRAME is the chat icon inside the cloned Roblox top bar.

Top level (bottom → top): Screen Mask (mask) · Game View (Preview Only, not UI) [locked] · Weapon Model (3-D, placeholder ·
not UI) · Loadout Tabs · Weapon Thumbnails · Weapon List · Weapon Info · Bottom Menu · Roblox Top Bar (core UI, not ours) ·
Build Info · Reference [hidden, locked].

- **Loadout Tabs**: Tab 1 (selected, white, joins the selected thumbnail) … Tab 4 (black); each = Tab rect + live Number.
- **Weapon Thumbnails**: Thumb 1 · Assault Rifle (selected: Selected Outline, White Frame), Thumb 2 · Pistol, Thumb 3 · Bat;
  each = Tile gradient, Picture Clip (mask) › Weapon Picture (placeholder), slanted Bottom Strip.
- **Weapon List**: Panel (black 47 %), Header (PRIMARY, dashed Divider = 9 dash rects), Rows:
  - Row · Assault Rifle (selected, equipped): Outline (yellow + glow), Card (white inner rim), Card Texture, Weapon Picture,
    Name, Equipped Check (Border, Fill, Check stroke).
  - Row · Burst Rifle / Pump Shotgun / Rocket Launcher / Sniper (locked): Card (mask › Fill, Shade Band, Stripes, Weapon Art),
    Name (ROCKET LAUNCHER sits in a "Name Clip" mask so it cuts off like the reference), Lock (traced vector; the shackle
    window and keyhole are real holes).
- **Weapon Info**: Panel (+ Panel Texture), Title Card (Card quad, Card Texture, Weapon Name, Description — live text with
  the reference's line breaks), Level (Track, Progress Arc (40 %) = arcData 144°, Arc Tip, Level "0", XP Now "40",
  XP Goal "100", Divider), Stats (Stat · Damage / Ammo / Range / Fire Rate / Reload Time = Label + Value), Equip Button
  (Border, Face, Face Texture, Label EQUIPPED).
- **Bottom Menu**: Band (mask › Fill gradient fading up, Halftone), Skins Button (traced Icon with black OUTSIDE stroke,
  Ring Hole, Label), Exit Button (traced 3-piece Icon, Label).
- Roblox Top Bar and Build Info are clones of the Round Won board's (2124:38, 2118:121) at the same board positions.

Fonts: **Luckiest Guy** for every game label — its lowercase gives the reference's mixed look ("AmmO", "FiRe RaTe",
"ReLoaD Time"), so the labels/description are typed in normal case. Build lines: Montserrat (from the clone).

## Mapping (2000×1301 frame, game view y 137..1189)
X = x×0.96. Centred parts Y = (y−137)×0.96+35 (everything except below). Bottom Menu Y = 1080−(1189−y)×0.96.
Top bar / build info = sibling clones. The Reference rect sits at y 35 (1920×1010), so it lines up with the centred parts;
the Bottom Menu sits 35 px lower than the reference by design (bottom-anchored).

## Textures from ui-resources.com (the site states no licence — credit the creators)
Downloaded 2026-11-16 from cdn.ui-resources.com (normal download, no filter problem), each in its own folder
`reference/ui_textures/dl/<id>/a.<ext>`; recoloured copies for Figma in `art/` (originals untouched):

| Used on | ui-resources item | Creator | id | File |
|---|---|---|---|---|
| Bottom Menu › Band › "Halftone (ui-resources · Sinister)" — bottom 9 % of the texture, ×3.2, navy, 60 % | "Halftone" (Effects / Halftones) | **Sinister** | 20 | `art/tex_halftone_fade_navy.png` |
| Every weapon card › "Stripes (ui-resources · Lines texture)" — TILE 0.12, white, 7 % (selected card: OVERLAY 35 %) | "Lines texture" (Textures) | not named on the site | 1129 | `art/tex_lines_white.png` |
| Weapon Info › Panel Texture › "Corner Halftone (ui-resources · Akie)" — white, 9 % | "Corner Halftone effect" | **Akie** | 1201 | `art/tex_corner_halftone_white.png` |
| Title Card + Equip Button › "Scratches (ui-resources · Scratch texture)" — TILE 0.5, grey, 20 % / 30 % | "Scratch texture" ("provided Scratch texture") | not named on the site | 146164592 | `art/tex_scratch_grey.png` |

Also downloaded while choosing (not used): 1020 Halftone top (Draticl), 1019 Halftone (Draticl), 23 Halftone (Sinister),
1200 Middle cutoff Halftone (Akie), 72 lines (sinister), 1081/1082 Speedline (Kek), 70 dots (sinister), 1043 Dirt (Kek),
485388083 Black/white lines, 102955468 Lines, 228386573 Black texture lines. Catalog snapshot: `work/catalog.json`.

## Placeholders
- Weapon Model = cut-out of the reference's gun (`art/gun_model.png`, scripts/prep.py colour rules + hand-traced barrel/stock).
- Thumbnails + the selected row's picture = the Round Won board's rifle / pistol / bat cut-outs (same image hashes).
- Locked rows' Weapon Art = InkShot's own renders (InkBurstRifle / InkShotgun / InkRPG / InkSniper from
  reference/deathscreen_final/preview/art/guns), MULTIPLY 55 %, tilted 18°.
- Names, numbers, stats, description, build lines are the reference game's.
- The yellow triangle at the reference's left edge hangs on a string: it is bunting in the 3-D room, so it stays in the
  Game View, not the UI. The blue floor mat, crates and red banner are the room too.

## Check
`figma_render.png` = final Figma export; `compare_render_vs_reference.png` = render (top) over reference (bottom).
Mean abs difference over the centred band 9.5 / 255 (regions 16–21, mostly from the painted-out preview room behind the
translucent panels). Not in Studio — getting it into the game goes through the usual plan → build route, asked first.

Scripts: `scripts/prep.py` (game view paint-out, gun cut-out, texture recolours), `scripts/geom.py` + `tracer.py`
(lock / SKINS / EXIT traces → work/geom.json), `scripts/build.js.tmpl` (Figma build; geometry pasted in), `scripts/pair.py`
(side-by-side crops). Run Python with `python3 -I` (the scripts add the user-site path for PIL/numpy/scipy themselves).

## 2026-11-16 later — the user's copies + Thumb 1 restyle
- The user took the parts out of the board: my Loadout Tabs / Thumbnails / Weapon List / Weapon Info now sit in their
  "Group 550" 2156:76 (the board 2158:226 keeps only Screen Mask, Game View, Weapon Model, Roblox Top Bar, Reference), and
  their working copy is GROUP **"Teleporting" 2156:77** › "Group 550" 2156:95 (at -8235, -4804; adds Server Status,
  Skins Button, Title). Edit that copy when they point at the loadout screen.
- "Change it to the selected style (see 2nd image)" on Teleporting's **Thumb 1 · Assault Rifle (selected) 2156:110**:
  first built as a full copy of their Selected · Legendary rarity card (1905:106 in GameplayShowcase › Weapon Cards: white
  3 px OUTSIDE stroke, gold border, orange sunburst/checker card, key badge) — then the user said to undo that and keep the
  old frame design, adding only "the selected angle with the stroke". Final Thumb 1 (still 124 × 118 at -8194, -4597.8):
  Selected Outline (RaritiesBackground) = the slanted rarity background (Legendary gold, white 3 px OUTSIDE stroke, other
  rarities hidden as in the card) → Tile = the slanted inner shape with the old grey gradient (#FCFCFC → #C8C8CB) →
  Picture Clip (mask = slanted inner shape, original rifle picture) → Bottom Strip (the old white slanted strip, masked to
  the slanted shape). Orange card layers and the key badge removed. The other copy (Group 550 2156:76 › 2158:61) is unchanged.
- `scripts/defringe.py` strips a cut-out's light halo (made for the orange version; not used in the final).
- Then "add the same selected" to Teleporting's **Row · Assault Rifle (selected, equipped) 2156:135** ("keep the x-axis …
  just change the shape"): the yellow quad Outline (selected) 2156:136 (and its yellow glow) was replaced by
  **Selected Outline (RaritiesBackground) 2191:38** — a copy of Thumb 1's (all rarity looks, Legendary shown, white 3 px
  OUTSIDE stroke) whose path is the rarity background scaled to the row height (×0.72) with only the points right of the
  centre line moved right, so the corners/slants keep their shape and the box stays exactly 313.44 × 86.4 at
  (-8106.8, -4355.12). The white Card 2156:137 and its Card Texture mask 2156:139 now use the rarity inner shape stretched the
  same way, inset 3.1 px (the thumb's gold width). Rifle picture, name and Equipped Check untouched.
  - **UNDONE the same day** ("undo I like how it was before"): the row is back to the yellow quad Outline (selected)
    (now 2192:38, copied from the untouched Group 550 copy, glow included), Card + mask back to the 297.12 × 72 quad.
    Only Thumb 1 keeps the slanted white + gold outline.

## 2026-11-17 — slime/gooey pieces on the NewInkShot WEAPONS screen
The user's current Weapon Loadout lives on the **NewInkShot** page (2214:918) as GROUP "Teleporting" **2214:919**
(WEAPONS title, close button, Group 550 2214:921 with the tabs, thumbnails, list, info, server status, Skins button).
"Add the slime/gooey designs to the Weapon Loadout" → asked which pieces; the user picked all four. Copies of the
NewInkShot originals (originals untouched), each its own group:
- **Title Slime Banner (NewInkShot · DOUBLE SPLAT) 2232:2** — GameplayShowcase's "Announcement/notication" band + its two
  Splats On Border, label removed, levelled (0°), ×0.84, behind WEAPONS. Title Underline 2214:1092 hidden; the Title got the
  banner label's black 6 px OUTSIDE stroke so it reads on lime.
- **Ink Splat · List Corner (lime) 2232:13** (behind the thumbnails/list, at the list panel's top-right corner) and
  **Ink Splat · Stats Corner (pink) 2232:17** (behind the stats panel, bottom-left corner; Ink recoloured #FD3AE4).
- **Level Jelly (lime · Points splat) 2232:21** — the lime "Points" jelly (Group 492) without its texts, ×0.63, body centred
  in the level ring, under the "0"; the "0" got the Points text's 6 px outline + drop shadow.
- **Close Button (pink splat) 2232:43** — the lobby's Cancel Button (pink splat circle + ✕), ×0.56, centred on the old
  Close Button 2226:3045, which is hidden (not deleted).
Render: `figma_render_slime.png`.
- **UNDONE the same day** ("actually undo it, undo everything you just did"): the five added groups (2232:2, 2232:13,
  2232:17, 2232:21, 2232:43) are deleted, Title Underline 2214:1092 and Close Button 2226:3045 are visible again, and the
  outlines added to the WEAPONS title and the level "0" are removed. The WEAPONS screen is exactly as before.
