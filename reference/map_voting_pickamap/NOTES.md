# PICK A MAP board (Figma) — 2026-11-15

Figma: Splatoon UI › InkShot, GROUP `Pick A Map` 2116:220 at (133278, 147), 1920×1080, right of "Ink Border · Idle".
Source: `ref_pick_a_map.webp` (the user's 2000×1301 video frame of another Roblox game's map vote; game view x 0..2000,
y 137..1189 = 2000×1052).

Mapping (uniform 0.96, anchor-aware, `scripts/geom.py`): top HUD (tutorial, match bar, level, Roblox bar) Y = (y-137)×0.96;
centred content (title, underline, cards) Y = (y-137)×0.96 + 35; bottom text Y = 1080 - (1189-y)×0.96. The 2000-wide view
is wider than 16:9, so at 1080 the centred content sits 35 px lower than the top HUD compared with the source. The hidden
Reference layer is the game view at 0.96 placed in the centred band (y 35..1045), so it lines up with the title/cards only.

Layers (97 nodes, 0 components): Screen Mask; Game View (Preview Only, locked: blurred world with all UI painted out,
`art/game_view.png`); Tutorial Progress (Title text rotated 3°, Steps: Track links, Step 1/2 Done ring + traced check vector,
Step 3 Current glow + glints + cyan ring + "3", Step 4 Locked ring); Match Bar (9 slot vectors, Red/Blue End, Red/Blue Player:
square, avatar, health bar track + fill, Timer); Header (PICK A MAP + Underline); Map Cards (Card 1 City Selected: white frame
quad, picture quad, Name, Voters › Voter 1 shadow/square/avatar; Card 2 Cabins; Card 3 Cargo with an empty picture slot);
Level (avatar icon, LEVEL 1, XP Track); Build Info (commit, branch, server id); Roblox Top Bar (core UI: button + logo, menu
pill, chat icon, badge); Reference (hidden, locked).

Fonts: Luckiest Guy for every game label (it matched the reference glyph heights within ~1 px when fitted by width;
Roblox ships it as Enum.Font.LuckiestGuy), Montserrat SemiBold for the build lines.

Placeholders: CITY / CABINS pictures are crops of the source with the names and the vote avatar painted out
(`art/city_pic.png`, `art/cabins_pic.png`); avatars are colour-keyed cut-outs (`art/avatar_red.png` used 3×,
`art/avatar_blue.png`). Card names, the tutorial steps, timer, level and build lines are the source game's text.

Checked: `figma_render.png` vs the reference per region (`scripts/compare.py`, each region against the reference at its own
anchor): match bar 7.6, cards 7.9, title 9.4, bottom 10.6 mean abs diff /255; top-left 19.1 and level 21.2 are mostly the
background (it is centred, the HUD is top-anchored). Fixes after the first render: top-bar red avatar zoomed (CROP) like the
source, stronger red glow, step-3 glints, level icon desaturated, title outline 4.2.

## 2026-11-15 rounds 2–3 (user's rarity cards)
- Round 2: the user added NonSelected · Common / Rare and Selected · Legendary rarity cards; scaled to the Map Cards' frame
  sizes (400.3 × 279.4 and 434.9 × 305.3) with a uniform rescale + a horizontal path stretch that keeps corners and the
  Selected slant (memory: figma-hud-file.md).
- Round 3: the user restyled them (Group 549, MAP 1/2/3) and asked for the map pictures. `scripts/pics4.py` builds
  `art/map1_city.png` and `art/map2_cabins.png` (vote avatar area cloned from its neighbours, names smooth-filled,
  quads warped to rectangles). Each card has a `Map Picture` group (mask = clone of its inner plate). MAP 3 stays empty
  like Cargo. `scripts/patchfill.py` (FFT patch-match) was tried first and rejected (blocky on this picture).
- Round 4 (11-15): MAP 3 = Tidewater overview capture (`art/map3_tidewater.jpg` = map_voting/build/captures/maps/tide_default.jpg), the user's pick.
- Round 5 (11-15): MAP 1 = tide_ctf, MAP 2 = test_default (copies art/map1_tidewater_close.jpg, art/map2_testingmap.jpg); names TIDEWATER PLAZA / TESTING MAP / TIDEWATER PLAZA (Fredoka 39.1 / 39.1 / 42.6).
