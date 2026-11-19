> Part of the INKWAVE → Roblox review ([index](00-README.md) · [plan](../../PLAN.md)). Source: [jaydendavisnc/inkwave](https://github.com/jaydendavisnc/inkwave) @ `53b9aa3`; `file:line` references point into that repo (M0 puts a local copy in `reference/inkwave/`). Written by a review agent on 2026-09-29.
> **Editor's notes:**
> - **Texture size.** The Roblox texture spec says uploads can be up to 4096×4096. Its UV section still says 1024, which looks stale. We keep textures at 1024² or below anyway, for mobile memory. EditableImage is a hard 1024².
> - **Terrain water.** The plan adopts Terrain water for the open sea. Terrain swimming would only matter for Humanoids, and the plan has none (PLAN §3.4).
> - **Stage building.** Clients build the visual stage locally from the shared data. The server stays headless for level geometry (PLAN §4.1).

# INKWAVE: Environment, Props, Decor & Textures (Roblox port brief)

**Conventions.** Units are metres with +Y up, right-handed like Roblox. Map (x,y,z)→(x,y,z)·S and `rotY`→`CFrame.Angles(0,rotY,0)` with no axis flips. The code's compass is +X east, +Z north (`polar(deg,d)=(cos,sin)`, environment.js:1105). The arena is centred on the origin with the Alpha base at −Z. Dressing lists are half-lists, mirrored (x,z)→(−x,−z) with rotY+π unless `mirror:false` (dressing.js:283). The sea surface is at y = −1.6.

## 1. Themes & sky

- **Theme per map** (config.js:202-206): Tidewater, Kelpline and Cargo use `day` by day; Halyard uses `golden`; every stage uses `sunset` at dusk.
- `setTheme()` (environment.js:2810) relights the scene and re-bakes the clouds (~0.2 s) plus a 256² PMREM sky env.
- The `night` factor (0 / 0 / 1) drives lamps, glow materials, lit windows, bridge lamps and the lighthouse beam.
- Ink self-glow is 0.07 / 0.10 / 0.20 (main.js:303).

| (environment.js:33-104) | day | golden (Halyard) | sunset (dusk) |
|---|---|---|---|
| Sun az/el → dir (x,y,z) | 222°/39° → (−0.58, 0.63, −0.52) | 194°/28° → (−0.86, 0.47, −0.21) | 206°/15° → (−0.87, 0.26, −0.42) |
| Sun colour × intensity | #fff0dc ×3.3 | #ffd9ae ×3.6 | #ffac4c ×4.6 |
| Hemi sky / ground×k / int; IBL | #b4d0ff / #dcc3a0×2.2 / 0.45; 0.45 | #aecaf0 / #cfb08a×1.8 / 0.42; 0.5 | #5e7fd6 / #c08a66×1.6 / 0.6; 0.42 |
| Zenith / mid / horizon / below | #1d6fdc / #5aa8f2 / #d4ecfa / #6fa4bd | #2a62b2 / #72a3d6 / #f0d8b8 / #5b7d90 | #1b2768 / #56509e / #ffa266 / #4a4f7a |
| Horizon glow; sun glow; disk | #fff4dc×0.05; #fff0cc; 1.25° | #ffbf80×0.3; #ffd29a; 1.35° | #ff8a4a×0.55; #ffb35c; 1.7° |
| Clouds lit / shade / cover | #ffffff / #a9bfdc / 0.46 | #f4fbf4 / #909fbc / 0.40 | #ffc39a / #62598f / 0.46 |
| Sea deep / shallow / crest / foam | #0a4f8a / #12a7b8 / #48e2d6 / #f7fcff | #0a3f53 / #16707a / #5fc9b6 / #fff6ea | #1a2c5e / #2f6f8f / #6a8fc4 / #ffe2cf |
| Marina channel / under-deck | #0b4552 / #05121a | #0d3a37 / #06110f | #132140 / #04060d |
| Far haze (1/m, max, falloff) | 1/1850, 0.9, 260 m | 1/1650, 0.9, 240 m | 1/1100, 0.9, 260 m |
| Arena fog; colour | 25–900 m; #c2e2f9 | 30–1000 m; #ddd0bc | 25–800 m; #e6966e |
| Grade exp / sat+vib / contrast / vignette | 0.9 / 1.1+0.12 / 1.09 / 0.20 | 0.95 / 1.05+0.12 / 1.10 / 0.22 | 1.0 / 1.05+0.10 / 1.07 / 0.28 |
| Split tone shadows → highs | (.92,.97,1.10)→(1.035,1,.955) | (.93,.98,1.09)→(1.06,1,.925) | (.88,.96,1.16)→(1.07,1,.88) |
| Bloom str / radius / threshold | 0.28 / 0.45 / 2.4 | same | 0.40 / 0.55 / 1.7 |

- **Post:** Neutral tone mapping, then a log-space grade, split tone and vignette (renderer.js:14-82).
- **Sky** (environment.js:145-412): a gradient on √elevation with a warm horizon band that is strongest toward the sun. The HDR sun disk blooms. At dusk the horizon opposite the sun is dimmed ×(0.70, 0.74, 0.95), so the far shore reads lavender.
- **Clouds:** stylised cumulus, ray-marched once per theme into a 2048×640 sky texture.
  - Flat bases at 1.15 km, cauliflower tops up to 3.3 km, heaps 0.6–1.5 km across.
  - Shaded bellies, bright tops and a silver lining.
  - Slow rotation (one turn per ~48 min) and a faint cirrus layer.
  - Golden adds god-ray shafts.
- **Haze:** every far object applies aerial perspective matched to the sky in its own shader, so the backdrop melts into the horizon.
- **Lights:** one shadowed directional sun (shadow map 1024/2048/4096 by quality, fitted to the arena), a hemisphere fill and sky image-based lighting.

## 2. Sea (y −1.6)

- **Mesh:** a polar grid of 74 rings × 128 segments out to 6 km, about 18.6k tris (environment.js:1602).
- **Swell:** 3 sine waves with wavelengths ≈ 52 / 57 / 28 m and ω 0.95 / 1.13 / 1.61 rad/s.
  - Amplitude is 0.035 m at deck edges, rising to 0.16 m beyond 70 m, and is ×0.45 inside Halyard's basin.
  - The CPU twin `waterHeightAt()` (environment.js:2744) bobs boats and buoys.
  - `seaState` (1 open sea, 0.15 marina) scales the spray at deck edges.
- **Surface:** 4 scrolling samples of one 256² tileable wave normal map (repeating every 120 / 24 / 10 / 3.4 m).
  - Deep colour offshore turns turquoise within ~8 m of the decks, with teal crests.
  - Schlick fresnel reflects the sky; sun glints are sharp.
  - Water under slabs is darkened ×0.2.
- **Foam:** a 0.75 m band on exposed deck edges, lapping bands moving outward to 3.4 m, and rings around piles, boats and buoys.
- **No sea inside the deck footprint:** the sea is discarded there. This matters on Kelpline, whose trench floor at −2.0 is below sea level.
- **Marina mode, Halyard only** (environment.js:465-625):
  - Calm basin with ripples bouncing off faces.
  - No water inside hulls; near-black water under floating decks; bottle-green channels.
  - Planar reflection (off on low quality), contact froth, sun caustics and a wet band on hull faces.

## 3. Backdrop & life (same on every stage; environment.js:2206-2740)

| Piece | Bearing / distance | Shape | Colours / behaviour |
|---|---|---|---|
| City skyline | plateau 600×360 m at 22°/900 m | 46 m street grid; 12–34 m blocks rising to 160–200 m; deco crowns + spires, slant glass tops, antennas, water towers. Landmarks: needle (13°/600 m, 170 m), twisting tower (27°/790 m, 197 m), domed hall (41°/590 m), twin towers + skybridge (5°/770 m) | pastel masonry (#eee4d2, #e8c4b0, #d4dbe1, #dcd4ea…), glass #a9c0d2, dome #9fcabd; shader windows reflect the sky; dusk ~40 % lit #ffdcaa |
| Hills/islands | 5 behind the city (1.3–1.6 km, ≤220 m) + 9 W/S (0.3–1.75 km) | smooth ridges, 152 lollipop trees | grass #7fb86f/#8fca74, woodland patches, rock ≈#c4c3bd, sand ≈#f9f1de, white shoreline |
| Lighthouse | islet 248°/178 m | 17 m banded tower, gallery, lantern, cottage | #f7f4ee/#ea7f6e, iron #4c5661; dusk 150 m beam #ffe2a8, 0.55 rad/s |
| Port | quay 210×80 m at −52°/335 m | 3 STS cranes (38 m legs, 100 m boom), ~170 containers | cranes #e8927f/#6fa6cf, booms #f3f0ea; pastel boxes #e9967a #7fb8c9 #e8c56b #a99fd3 #8fcf9f |
| Suspension bridge | 97°/960 m → 150°/890 m | 948 m deck at y 32, ~100 m towers, catenary cables | deck #d8d3ca, towers #e59c86, cables #d98c77; dusk lamp strings |
| Ferris wheel | city shore ≈4° | R 24 m, 18 gondolas, 0.045 rad/s | #f6f3ee + pastel gondolas |
| Sailboats ×7 | circling 150–420 m | 7 m sloops, heeled, ~1 m/s | white, #6fa6cf stripe |
| Buoys ×14 | red/green channel pairs toward the port + 6 round the arena | 1.3 m can buoys, bob ±6 cm | #ef6b61/#4fb47e, #ffd463, #f7f5f0, #ef9d61 |
| Gulls ×11 | 4 flocks 18–30 m up | ~3.5 m span, shader wing flap + glides | #fbfbf8, tips #9aa3ad |

- **Dock kit** (non-marina deck edges; environment.js:2013-2203):
  - Timber piles (r 0.2, #b99c7d) every ~3.4 m, plus a 7 m grid of concrete piles under the slabs; an algae band at the waterline.
  - Tyre fenders (#3b3f47) and ladders.
  - Tidewater and Kelpline also get bobbing moored boats with mooring dolphins and ropes: an 8.6 m fishing boat (white/#5f93b8/#d0675c) off +X, and a 6.4 m launch plus a 3.4 m rowboat off −X.
  - Cargo sets `envBoats:false`, so it has no moored boats.
- **Per stage:**
  - Tidewater (50×88 m) and Kelpline (48×96 m): open sea plus the dock kit.
  - Halyard: marina water, and the stage builds its own edges and boats.
  - Cargo: a footprint turned 35° (29 slabs), with moored ships instead of boats.

## 4. Decor (decor.js, ≈12 draws)

- **Spawn pads** (decor.js:225-269):
  - Positions: Tidewater (0,2.2,∓39.2), Kelpline (0,3.2,∓44), Halyard (0,2.4,∓42), Cargo local (0,2.6,−43.6) turned 35°.
  - Base: a bevelled ring Ø4.44 × 0.1 m in semi-metallic #2b2f3a, with a #9aa3ad lip and 24 bolts.
  - Face (r 1.95; shader decor.js:70-117): glossy near-black, with a team-ink pool (~55 % of the radius) that swirls slowly around a white squid emblem.
  - Glowing team rings at 95 % and 60 % of the radius, a scrolling 36-dash track, 72 ticks, and 6 outward chevrons rotating at 0.35 rad/s. The glow breathes ±15 %.
  - `pulse(team)` on respawn or super jump: a ring wave sweeps out in ~1 s and decays at 0.9/s.
- **Spawn barrier:** an open cylinder r 4.2 × 2.6 m in additive team colour, with a hex lattice and a rising scanline, fading upward.
  - Alpha goes from 0.12 to 0.67 as an enemy closes to within 4 m.
  - Spawn deck tops use 0.6 m tiles with a 0.35 m yellow/charcoal chevron band at the edges (levelMaterial.js:346).
- **Lamps** (12 / 10 / 12 / 0 per stage; no colliders):
  - A 5.05 m fluted cast-iron post (#2f3947) with gold rings (#d9b45a) and a swan-neck arm reaching toward mid; lantern at 4.9 m.
  - Emissive #ffd9a0 at 0.22 by day, ~3.8 at dusk, plus warm deck light pools (#ffc48a, r 10 m) at dusk (levelMaterial.js:11-36).
- **Palms** (2 / 2 / 4 / 0): curved banded trunks 4.7–5.2 m (#9a7650/#7d5c3d), 12 fronds of V-folded leaflets (#356f35→#86c55e), coconuts, wind sway.
- **Team flags** (4 per stage): a 4.36 m pole (#e3e0d8) with a rippling 1.7×1.06 m cloth in team colour bearing a white squid roundel.
- **Boundaries are level blocks, not decor:**
  - Cream back walls with the INKWAVE mural: 3.6 m on Tidewater (#ece4d4), 4.2 m on Kelpline (#e8dfcf).
  - Jumpable 0.6×1.05 m sea railings (slate #a9b4bc / steel #5f7592).
  - Halyard uses the clubhouse wall and capped perimeter piles; Cargo uses yellow-banded quay edges.
- **String lights, bunting, banners** (props.js:1747, 2671):
  - String lights: charcoal cable with glowing bulbs every 0.45 m (#fff0c9) on concrete-footed posts. Tidewater has 2 runs, Kelpline 3.
  - Bunting: 18–20 m behind each spawn, alternating team ink and white.
  - Banners: 2 per base, a 3.6 m pole with a 0.8×1.9 m cloth.
- **Signage:** billboards on twin posts with gooseneck spotlights, neon wall signs (tubes glow ×6), street signs, fingerposts, and 3D channel letters (HALYARD MARINA, FUEL DOCK, CARGO TERMINAL, GATE 4, CARGO/K7).

## 5. Props

**How the kit works** (props.js:3093):
- Static parts are merged per material bucket:
  - `paint` (atlas, roughness 0.6), `gloss` (clearcoat 0.36), `metal`, `wood`, `rubber`, `foliage`.
  - `glow` (unlit; ×0.5 by day, ×1 at dusk), `fence` (alpha chain-link), and `blob` contact shadows.
  - Each bucket has a `~ns` twin that casts no shadows.
- Palette (props.js:25): offwhite #f2eee6, concrete #d2cdc3, charcoal #474950, galv #c5cbd0, wood #cc9d66, teal #47aea3, tealdark #2f7f78, coral #e9836c, mustard #e5b94d, lavender #a79be0, navy #35405a.
- Free-standing props give the level solid collision boxes that cannot be inked (props.js:3169). Three flags modify them:
  - `roof`: an off-limits top that players slide off.
  - `perch`: a top you can walk on but never ink.
  - `rail`: blocks kids only.
- Wall-flush items and thin poles have no colliders.

Counts below are from a headless run:

| Stage | placements | tris high (low) | colliders | heaviest |
|---|---|---|---|---|
| Tidewater | 144 | 134k (101k) | 82 | string lights, posters, bike racks |
| Kelpline | 130 | 120k (89k) | 70 | string lights, pipes, container doors |
| Halyard | 219 | 511k (449k) | 149 | clubhouse 48k, tug 44k, pier edges 44k, houseboat 36k, yachts 34k |
| Cargo | 223 | 431k (380k) | 428 | container dressing 130k, cranes 60k, ships 32k |

**Tidewater** (dressing.js:10-93)
- *Cover (collidable):* benches, bins, bollards, vending machines (1.0×1.86×0.78; FIZZ CURRENT teal, TIDE SNACKS coral), the kiosk billboard, team banners, speaker stacks, barrels, a pallet, tyres, cones, a planter, an 8 m floodlight, a bike rack, a propane cage, crates, a moped, coolers.
- *Dressing only:* striped kiosk awning, AC unit, bunting, pink squid neon, fuse boxes, the FERRY TIMES board, cable trays, 16 posters, stickers, a hose reel.

**Kelpline** (dressing.js:196-275): the same family, plus:
- Gantry-deck railings (13.2 m, #dde2e6) and KRAKEN LINES container doors.
- Orange/white water barriers and a KRAKEN LINES billboard behind spawn.
- Sun-and-waves neon, a pallet jack, sandbags and a picnic table with a parasol.
- Ladder, pipes and signs down the 2 m trench.

**Halyard** (props-marina-dock.js, props-marina-vessels.js)
- *Pier edges* (48 runs, dock:416):
  - Tarred timber piles (#8b7a67 over tar #2e2a27, with slime and mussels) and a 0.28 m whaler (#86745f).
  - Cleats, black fenders, a rubber D-fender strip and ladders.
  - Perimeter piles stand 0.82 m proud with galvanised caps.
- *Yacht club* (dock:971; the 48 m facade behind spawn), in render #efe8da, navy #23385c and gold #caa251:
  - THE GALLEY and CHANDLERY shopfronts and an upper storey.
  - A gabled pavilion up to 9.6 m with a navy fascia reading "HALYARD MARINA · YACHT CLUB".
  - Slate roofs (#5f6d7c), chimneys, a cupola and a flagstaff.
  - Also on the quay: a boathouse (teal weatherboard #8fb8b4), a harbour-office kiosk, café sets, racks, a site map and shore-power pedestals.
- *Required cover (exact colliders):*
  - Fuel pumps 0.8×0.8×1.25 (blue #2f5f9e), dock box 1.8×1.2×1.0, pump-out 1.6×2.2×1.8, keel blocks 1.8×2.0×1.2, quay crates 2.2×1.6×1.2.
  - The fuel-hut kit (with a FUEL · ICE · BAIT sign), the FUEL DOCK sign mast, a travel lift (blue #2d5f9a, yellow bogies) and a scaffold.
  - Beacon crowns: mini red/white lighthouses with blinking lanterns at the lane seam.
- *Vessels* (the hulls are level blocks; props add the detail):
  - Car ferry, 32×10 m: navy hull (#3f5372), red boot-top (#b04a3f), marked car deck (#a1ada3), white cabin with navy/teal/coral livery, Kraken funnel, spinning radars, and "KRAKEN LINES" lettering with a roundel on the hull.
  - Tug NUDGE on blocks: brick-red (#9c4838), tyre fenders, board ramp; the H-bitt and winch have colliders.
  - Houseboat SEA SHANTY: teal hull, cream cabin, roof garden.
  - Dinghy on a trailer (cover).
- *Outside the arena:* floating marina walkways with fingers, 9 named yachts or fishing boats per side, RIBs, a 72 m breakwater with a green light, and channel markers.

**Cargo** (stages/cargo/props.js, placements :1741, everything turned 35°)
- *K7 gantry crane* (:325), yellow #d9a93c:
  - Rails at x ±21, legs at z ±6, portal beams at 17 m.
  - Girders at 18.6 m run from the machinery house (x −33) to a boom raised 80°.
  - A trolley and cab, and a spreader holding a 40′ TIDEBANK box; "CARGO" and "K7" lettering in #23456b.
  - Collision: legs are off-limits colliders, bogies are 1.2 m cover, and the overhead steel is a perch.
  - A second crane, K6, stands at z −64.
- *Ships* (visual only): TIDEBANK (navy #2e3f5c, red boot) and CORAL MAXIMA (slate #3c4650, blue boot).
  - 110×26 m with the deck at 5.2 m and 3–5-tier deck cargo.
  - Aft accommodation block and giant hull names.
- *Containers:* level blocks of 2.44×2.6×6.06 m (20′) or 12.19 m (40′).
  - Muted liveries: #a8583f #3d5f8c #3f8580 #c99a3c #56794f #7d3f45…
  - Door and reefer-end hardware is generated automatically; logos come from murals.
- *Set:*
  - The ops building with a 20 m control tower (spawn), GATE 4, and a reefer rack with a grate catwalk.
  - Hatch covers (#4f6d8c) and vehicles: tractor with chassis, reach stacker, straddle carrier, forklift, pickup.
  - Lashing cages, a flat rack, light towers, 26 m masts and signboards.
  - Quay edges with tee bollards, rails, gangways, and the backyard terminal.

## 6. Murals, atlases, texlib

- **Mural atlas** (murals.js, 2048², drawn under the ink on level faces):
  - Four 2048×256 strips. Each holds one 1024-px design twice and repeats every 8× the face height:
    - INKWAVE banner for back walls: a navy #27304d band with mustard/coral rules, a teal blob with a cream squid, coral "INKWAVE", and "TURF RIOT • TIDEWATER PLAZA".
    - Teal/cream chevron band for divider walls.
    - TIDE SNACKS sign for the kiosk.
    - KRAKEN LINES logo (cream on transparent) for containers.
  - Stage decals (ids 4–11):
    - Halyard (murals.js:185-361): ferry car-deck markings (32×10 m at 64 px/m) and cabin livery with HALYARD and the Kraken roundel.
    - Cargo (cargo/murals.js): floor paint for slots, lane edges, arrows, 20 km/h roundels, zebra crossings and BERTH 4; KRAKEN LINES and TIDEBANK 40′ logos; and the Landing ring reading "K7 · KEEP CLEAR".
- **Props atlas** (props.js:323-1006, 2048²):
  - 4 brand billboards: KRAKEN LINES, TIDE SNACKS, SQUIDKID SKATE, BARNACLE BREW.
  - Vending art, banner emblem, container stencil, hazard stripe, the SK8 SQUAD graffiti tag.
  - 12 posters plus the INK THE TOWN print, menus, 16 stickers, 8 street signs, fingerpost blades and labels.
  - Fonts: Titan One and Rubik 800.
- **Decor canvases:** squid emblem (256²) and flag (512×320). Marina and Cargo lettering is 3D stroke-font geometry, not texture.
- **Texlib** (texlib.js:211-1170): GPU-generated tileable PBR (albedo in sRGB, normal +Y, ORM + height) at 512², or 256 on low/medium.
  - `tint` layers are ~0.8 neutral grey, multiplied by the block colour.
  - `mask` layers carry their own colours (rust, bare timber), with alpha marking where paint covers.
  - Pattern-to-layer mapping: levelMaterial.js:79-90.

| Layer (repeat) | Look | Mode | Roblox base |
|---|---|---|---|
| concrete 4 m / pavers 4 m | 2 m cast panels, tie holes / 2 m slabs, 15 mm dark joints | tint | Concrete / Pavement |
| tiles 2 m, glasstile 1.2 m | 0.5 m glazed tiles / 0.1 m glossy mosaic | tint | CeramicTiles |
| asphalt 2 m, cargo:tarmac | fine aggregate (+ sealed cracks, oil) | tint/mask | Asphalt |
| boardwalk 2 m, planks 2.24 m, rampboard 1.6 m | 0.25 m planks + nails / 140 mm hardwood + screws, silvering / scaffold boards + cleats | own (#c9a378, #ad8f75, #998063) | WoodPlanks |
| metalpanel 2 m, corrugated 2.4 m, hullpaint 3.2 m | riveted panels / 0.3 m container ribs / welded plating, chips, rust #8f5430 | tint/mask | Metal |
| hazard 2 m | 12 cm 45° stripes #f5c429/#242426, worn | own | SmoothPlastic |
| grate 1.2 m | 75 mm galvanised bar grating, alpha holes | own | alpha Texture |
| brick 2 m / rubber 2 m | running bond / EPDM granules | tint | Brick / Rubber |
| nonslip, yard, cargo:quay | car-deck grit + lashing sockets / broom-finished slabs + stains / apron slabs | mask | Concrete |
| gelcoat 2.4 m | gloss GRP panels | mask | SmoothPlastic |
| weatherboard 2.4 m / render 2.4 m | lap boards peeling to grey / plaster, cracks | mask | WoodPlanks / Plaster |
| treads, gangdeck, cargo:chequer | checker steps, yellow nosing #edb82b / ribbed aluminium / chequer plate | mask/own | DiamondPlate |
| stonestep 1.92 m | limestone steps, dark insert | mask | Limestone |
| detail, gel | micro-detail / wet-ink normal | — | skip / ink system |

- **Export as image assets:**
  - Both atlases, split into 1024² sheets (Roblox caps uploads at 1024; the strips tile at 1024×256).
  - Stage decals, the emblem and the flag.
  - Spawn-pad layers (ring, dashes, ticks, chevrons) as separate alpha PNGs.
  - ~20 texlib layers as Color/Normal/Roughness/Metalness maps.
  - Per-theme skybox faces, a foam strip, a shallows gradient, chain-link and a blob shadow.
  - All of these already exist as canvases or render targets; capture them from tools/props-lab.html and texlib-lab.html.

## 7. INKWAVE performance approach

- **Merging:** everything is merged by material, sharing one palette and one atlas.
  - Props: ≈ 9–15 draws plus 5 instanced sets.
  - Decor: ≈ 12 draws.
  - Backdrop: ≈ 5 meshes plus 5 instanced sets.
- **Animation:** only through uniforms and instance matrices. Flags, palms, bunting and gull wings move in vertex shaders.
- **No LOD.** Quality presets instead scale:
  - segment counts (×0.6 / ×0.8), shadow map size (1024–4096), bloom and ambient occlusion (GTAO);
  - texlib size (256/512) and marina reflection resolution.
- **Other savings:** small, flat and far parts sit in no-shadow buckets; clouds and the env map are baked once per theme.
- **Backdrop budget:** ≈ 120k tris (terrain 45k, city 27k, trees 24k, set-pieces 12k, animated 12k), plus 19k for the sea.

## 8. Roblox port notes

**Lighting and post-processing starting values.** Use Lighting.Technology = Future, then tune against assets/stages/*.webp, because Roblox's tone curve differs from three's Neutral.

| | Day | Golden (Halyard day) | Dusk |
|---|---|---|---|
| ClockTime @ GeographicLatitude 41.7* | 14.2 | 15.4 | 16.7 |
| Brightness | 3 | 3 | 3.5 |
| ColorShift_Top / _Bottom | 255,240,220 / 40,32,24 | 255,217,174 / 45,35,25 | 255,172,76 / 60,38,28 |
| OutdoorAmbient / Ambient | 140,150,168 / 70,76,88 | 145,148,160 / 72,72,80 | 96,104,150 / 55,55,80 |
| EnvironmentDiffuse / SpecularScale | 0.45 / 0.6 | 0.5 / 0.6 | 0.4 / 0.75 |
| ExposureCompensation; ShadowSoftness | −0.15; 0.12 | −0.07; 0.15 | 0; 0.2 |
| Atmosphere Density / Offset | 0.24 / 0.2 | 0.28 / 0.2 | 0.33 / 0.15 |
| Atmosphere Color / Decay | #c2e2f9 / #9cc6ee | #ddd0bc / #aab8cc | #e6966e / #7c6fb0 |
| Atmosphere Glare / Haze | 0.2 / 0.6 | 0.8 / 1.5 | 1.8 / 2.2 |
| Clouds Cover / Density / Color | 0.5 / 0.7 / #ffffff | 0.42 / 0.6 / #f4fbf4 | 0.5 / 0.65 / #ffc39a |
| Sky SunAngularSize; StarCount | 10; 0 | 11; 0 | 14; 0 |
| Bloom Intensity / Size / Threshold | 0.3 / 20 / 2.4 | 0.3 / 22 / 2.4 | 0.45 / 28 / 1.7 |
| ColorCorrection Contrast / Saturation / Tint | 0.08 / 0.14 / 255,252,247 | 0.10 / 0.10 / 255,247,236 | 0.07 / 0.08 / 255,240,228 |
| SunRays Intensity / Spread | 0.03 / 0.4 | 0.08 / 0.6 | 0.05 / 0.8 |
| Terrain WaterColor | #0f5a8f | #0d4648 | #1a2c5e |
| WaterReflectance / Transparency | 0.7 / 0.15 | 0.6 / 0.2 | 0.85 / 0.1 |
| WaterWaveSize / Speed | 0.12 / 10 | 0.05 / 6 | 0.12 / 10 (Halyard 0.05 / 6) |
| Night kit | off | off | ≤12 lamp PointLights #ffc48a (range ≈10 m), Neon on, beam |

\*The ClockTime values are my estimate, assuming a simple equinox sun path. Before relying on them:
- Check with `print(Lighting:GetSunDirection())`.
- Rotate the stage root about Y until the sun's bearing matches the vectors in §1: the sun comes from −X/−Z, beside the lanes that run along Z.
- Roblox has no vignette or split tone: use a ScreenGui radial overlay for the vignette, and let TintColor carry the warm cast.

**Sky**
- Export skybox faces per theme from the sky shader: gradient, horizon glow and cirrus, but no sun disk, since Roblox draws the sun.
- Paint the lower hemisphere in the below-horizon colour so the edge of the water disappears.
- Use Terrain Clouds for the cumulus.

**Water at y = −1.6·S**
- **Terrain water, from the arena out to ~2 km.** It gives native waves, sky reflection and Atmosphere integration, and is cheap on mobile.
  - Carve Air inside hulls, and wherever the deck floor dips below −1.6 or can be seen through (Kelpline's trench and grates).
  - Disable `Swimming` and treat y < −1.6 as the splat line.
- **Overlays for the INKWAVE look:**
  - An ~8 m turquoise shallows ring (#12a7b8 fading to clear, 2 cm above the water).
  - Foam Beams (0.75 m wide, scrolling lace texture) on exposed deck edges, and ring decals at piles.
  - Dark planes under the decks (#05121a, 35 % transparent) and a bottle-green tint near Halyard's hulls.
  - Planar reflections cannot be matched.
- **Custom mesh water** (a Part with Reflectance and scrolling Textures) only if you want a flatter toon look. Skip EditableMesh swell on mobile.
- Port `waterHeightAt()` into a shared module.

**Backdrop**
- Bake everything 700 m or more away (city, bridge, far hills, ferris wheel) into each theme's skybox. Parallax across the arena is at most 3°, and the dusk bake carries the lit windows and bridge lamps.
- Keep these as low-poly MeshParts (~40–60k tris, with no shadows, collision or queries), moved by one client script:
  - the lighthouse, with a Neon cone beam;
  - the port and near islands;
  - boats, buoys, gulls and the dock kit.

**Build method**
- *Parts, with Decal or SurfaceGui artwork:* crates, pallets, containers, boxes, whalers and piles, bollards, benches, cabinets, vending bodies, billboards, hut shells.
- *Beams:* string lights (CurveSize for sag, a bulb texture, LightEmission 1), bunting, ropes, cables, foam lines.
- *MeshParts:*
  - Pipeline: export with three's GLTFExporter from the lab pages, then Blender, then FBX.
  - Bake vertex colours into one shared palette texture; don't rely on imported vertex colours.
  - Use for: lamps, palms (DoubleSided), flags (skinned), rings, tyres, cones, bikes, pumps, vessels, the clubhouse kit, the travel lift, beacons, vehicles.
  - Budgets: K7 crane ≤15k tris, each ship ≤6k.
- *Creator Store* (mesh-only assets, re-coloured to the palette, with licence and triangle count checked): gulls, yachts, forklift and pickup, drums, pallets, tyres, bikes, palms.
  - Never for the branded landmarks: the ferry, NUDGE, the clubhouse, K7, TIDEBANK and the fuel dock.
- *Spawn pad:* a Neon rim plus a SurfaceGui (LightInfluence 0) of rotating ImageLabels, with a tweened pulse.
  - The barrier is an open-cylinder MeshPart in ForceField material, tinted team colour.
- *Glow bucket:* Neon at dusk, tinted SmoothPlastic by day.

**Materials**
- **`tint` layers → MaterialVariant.** ColorMap × Part.Color is the same maths INKWAVE uses.
  - StudsPerTile = repeat × S.
  - Pattern = Organic for asphalt, rubber and render.
- **ORM maps:** split them (G → RoughnessMap, B → MetalnessMap) and multiply cavity into the ColorMap. Normals are OpenGL +Y, the same as Roblox.
- **`mask` layers:**
  - On MeshParts, use SurfaceAppearance with AlphaMode TintMask and Color.
  - On Parts, bake one variant per paint colour.
- **Grate and chain-link** need alpha, which MaterialVariants lack: put a Texture on a transparent Part.
- **Murals:** a Decal for a full face, or a SurfaceGui ImageLabel for a placed rectangle, under the ink layer.

**Budgets and streaming (mobile)**
- **Triangles:** keep visible tris to about 250k or less.
  - Split: props ≤ 150k, level ≤ 20k, backdrop ≤ 60k plus the skybox.
  - Tidewater and Kelpline fit at INKWAVE's low detail (~90–100k).
  - Halyard and Cargo need ~65 % cuts: drop detail under 5 cm, turn lettering into decals, use one ~300-tri container door mesh, and hold the crane to ≤15k and the clubhouse to ≤10k.
- **Instances:** about 3–4k BaseParts or fewer per stage.
  - Reuse MeshIds so repeated props auto-instance.
  - Turn CastShadow off on INKWAVE's `~ns` parts and on the backdrop.
- **Collision:** only where INKWAVE has collider boxes (82 / 70 / 149 / 428 per stage).
  - Use invisible anchored Parts with CanQuery on, tagged Uninkable, Roof, Perch or Rail.
  - Turn CanCollide, CanQuery and CanTouch off on all visual meshes.
- **Streaming:**
  - Turn StreamingEnabled on.
  - Make each stage one Model with ModelStreamingMode Persistent and StreamingIntegrityMode PauseOutsideLoadedArea.
  - Parent only the active stage to the workspace; keep the others in ServerStorage.
  - Far meshes not baked into the sky: set Model.LevelOfDetail = StreamingMesh.
- **Textures and lights:** textures ≤ 1024², MaterialVariants at 512²; no PointLights by day.
