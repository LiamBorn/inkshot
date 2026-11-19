> Part of the INKWAVE → Roblox review ([index](00-README.md) · [plan](../../PLAN.md)). Source: [jaydendavisnc/inkwave](https://github.com/jaydendavisnc/inkwave) @ `53b9aa3`; `file:line` references point into that repo (M0 puts a local copy in `reference/inkwave/`). Written by a review agent on 2026-09-29.
> **Editor's note:** verified in the Roblox docs, `Decal.TextureContent` accepts an EditableImage and `Texture` inherits from `Decal` (it has `ColorMapContent` plus `OffsetStudsU/V` and `StudsPerTileU/V`). So the see-through `Texture`-per-face overlay is the preferred visual path (PLAN §4.2), and Spike A confirms it.

# INKWAVE subsystem report: ink painting, stages, minimap, nav

All numbers marked **(measured)** come from running the repo's own `Level`, `PaintSystem`, `PropKit` (headless) and `NavGraph` in Node with an in-memory import hook that maps `three` to `vendor/three`. No files were written. Units are metres, Y is up and both engines are right-handed.

## 0. Architecture
- **Two ink representations** (paint.js:1-26):
  - **CPU grid.** Gameplay truth: 0.25 m cells per face, 1 byte each.
  - **GPU atlas.** Visual only: one RGBA8 render target, 4096² on high/ultra or 2048² on low/medium (main.js:218).
  - Both evaluate the same seeded blob edge. Everything drawn past that edge is cosmetic and never claims turf: rays, satellite droplets, spatter, wall drips, specks.
- **Geometry** is a list of oriented boxes. Each box face is the unit of painting, collision and queries. The level mesh is generated from the boxes.
- **Online:** every non-cosmetic `splat()` is recorded by its owner and replayed on every peer, so all grids match. The host's `coverage()` decides the result (netmatch.js:19-21, 107-111, 434-442; match.js:216-227).

## 1. Level model (level.js)
- **Block list** (level.js:27-31): `single` + `half` + mirrored `half` + `extra` prop colliders. Prop colliders become `{paint:false, hidden:true}` boxes/oboxes with optional `roof`/`rail`/`perch` flags.
- **Block kinds** (62-94):
  - **`box`**: `min`/`max`.
  - **`obox`**: `center`, `size`, `rotY` in degrees. Axes are `[(cosθ,0,−sinθ), (0,1,0), (sinθ,0,cosθ)]`, which equals `CFrame.Angles(0, θ, 0)`.
  - **`ramp`** `{low, high, width, thickness=0.6, thin?}`: a tilted slab whose top plane runs from the low edge-centre to the high edge-centre.
    - `s = normalize(high−low)`, `side = UP × flatten(s)`, `n = s × side` (flipped so n.y > 0). `side` is negated if needed so that `side × n = s`.
    - The slab starts 0.6 m before `low`, along the slope: `a = low − 0.6·s`.
    - `thick = thin ? thickness : max(thickness, rise·n.y + 0.35)`, so non-thin ramps reach down into the floor.
    - `center = mid(a, high) − n·thick/2`; half-extents `(width/2, thick/2, (len+0.6)/2)` on axes `[side, n, s]`.
- **Flags** (44-58):
  - `paint = paint!==false && !grate && !rail`
  - `grate`: walkable for kids; squids, ink and shots pass through; never inked.
  - `rail`: collision-only railing. Kids are blocked but can stand on top; squids, shots and ink pass.
  - `roof`: top is never inked and anyone standing on it slides off (actor.js:448-492, push toward the nearest edge at `min(9, 3+14t)` m/s).
  - `perch`: walkable top, never inked.
  - `noNav`, `hidden`.
  - `noPaint: [normals]`: faces whose normal·n > 0.9 are not inkable.
  - `mural: [{n, id}]`: decal id (cosmetic; ink covers murals).
- **Mirror** `mirrorDef` (407-415): (x,z)→(−x,−z).
  - Box: `min=[−max.x, min.y, −max.z]`, `max=[−min.x, max.y, −min.z]`.
  - obox: negate the centre; `rotY` is unchanged.
  - Ramp: negate both endpoints.
  - `mural`/`noPaint` normals: negate x and z.
- **Broadphase**: a 4 m XZ spatial hash over bounds ±8 m (108-138).
- **Point helpers**: `pointInBlock` (OBB test with pad) and `pointInside` (solid blocks only; grates, rails and props count).
- **`groundHeight(x,z,yMax)`** (388-404): highest top-plane hit among solid blocks with `axes[1].y ≥ 0.5`.
- **Faces** (159-206): up to 6 per non-hidden block.
  - An underside (n.y < −0.5) is kept only if the block bottom is ≥ 0.5 m. A face is dropped if every point on a ~1.25 m lattice, 0.03 m outside it, lies inside another solid block (209-220).
  - **Frame on floors and ramps**: `u` = the in-plane axis most aligned with world X, `v` = the other, flipped so v.z ≥ 0 when |v.z| > 0.3; then `u = v × n`. On an axis-aligned top this gives **u = −X, v = +Z**, origin at the (maxX, minZ) corner.
  - **Frame on walls**: `v` = the in-plane axis most aligned with world up (v.y ≥ 0), `u = v × n`, so u runs left→right seen from outside.
  - Geometry: `origin = centre + n·h_k − u·su/2 − v·sv/2`.
  - Classification:
    - `wall`: |n.y| < 0.3
    - `turf`: n.y > 0.7 (slopes up to ~45°; all ramps and stairs qualify)
    - `ceiling`: n.y < −0.5
    - `paintable`: `block.paint && n.y > −0.5`, minus `noPaint` normals and minus `roof`/`perch` tops (197).
- **Render mesh** `buildGeometry` (248-385) is cosmetic: exposed edges get quarter-round bevels of `min(b.bevel ?? clamp(0.14·minHalf, 0.04, 0.13), 0.45·minHalf)`, and edges flush with other geometry stay sharp. Grates render separately, double-sided, with cut-out bars: 4 cm bars at 7 cm pitch, 2 cm cross-bars every 20 cm (levelMaterial.js:275-285).

## 2. Paint data model (paint.js)
- **CPU grid** (`_initGrid` 269-293):
  - Per paintable face: `nu = max(1, round(su/0.25))`, `cu = su/nu` (likewise `nv`, `cv`), so cells tile the face exactly and are ≈0.25 m, measured along the slope on ramps.
  - Storage: one global `Uint8Array grid` (0 none, 1 team0, 2 team1) and `dead` (Uint8). Index is `f.grid + j·nu + i`.
  - **No age or wetness on the CPU.**
  - A cell is `dead` when its centre, lifted 0.06 m along the normal, is inside another solid block (props included). Dead cells can still be written but never count as turf.
  - `turfTotal` / `turfArea` count live cells on `turf` faces. `counts[2]` holds live turf cells per team. `version` increments on every change (minimap polling).
- **Atlas layout** (239-266):
  - Every paintable face gets a rectangle `ceil(su·ppm)+16 × ceil(sv·ppm)+16` (8-texel pad). Shelf-packed, sorted by height, no rotation.
  - Density starts at `maxDensity` (30 px/m for 4096, 18 for 2048) and is multiplied by 0.92 until the pack fits (≤ 30 tries).
  - Achieved density **(measured)**: 4096 → 27.6 / 30 / 30 / 30 px/m; 2048 → 12.9 / 15.2 / 16.6 / 14.0 px/m (Tidewater / Kelpline / Halyard / Cargo).
- **Atlas channels** (10-15), premultiplied:
  - R = team share. Colour is blended "over" (srcα, 1−srcα), so the newest splat wins at borders.
  - G = wetness, set to 1 on landing.
  - B = per-splat tone `hsh(seed·1.73)`.
  - A = coverage with a ~3-texel smooth profile, **MAX-blended**, so redrawing a growing splat is idempotent (323-331).
  - Mipmapped. Lookups clamp gradients to ≤ 8 texels so filtering never bleeds across the padding.
- **Drying** (336-354, 620-628): a reverse-subtract pass removes k/255 of G, k = floor(acc·40) in steps of 2…12, i.e. 40/255 per second, so ink goes from wet to dry in ≈6.4 s. The shader treats ink as "fresh" while `smoothstep(0.3, 0.97, wet)` is non-zero, ≈4.5 s.
- **What is paintable:**
  - Yes: every visible face of layout blocks (floors, walls, ramp tops and sides, container sides, tops of walls). Faces with 0.3 ≤ |n.y| ≤ 0.7 are inkable but earn no turf; no current stage has any.
  - No: grates, rails, all prop colliders (hidden, so they have no faces), `roof`/`perch` tops, ceilings/undersides, and `noPaint` faces.
  - Water is not a surface: splats only touch faces within reach.

## 3. Splat
- **API** (393): `splat(center, radius, team, {seed, stretch:Vec3, stretchAmt=1, kind, instant, cosmetic}) → m² newly claimed`.
  - `speck(center, r≤0.12, team, seed)`: cosmetic, GPU only (474).
  - `ripple(pos, amp, λ, speed, life)`.
  - Queries: `sample`, `sampleWorld`, `coverage`, `regionStats`.
- **Kind** (381-388): `shot, line, blast, bomb, trail, drop, roll, speck`. If `kind` is omitted:
  - with `stretch`: `stretchAmt ≥ 1` → line, else shot;
  - otherwise R ≥ 1.9 → bomb, ≥ 1.05 → blast, < 0.3 → drop, else trail;
  - cosmetic → speck.
  - `roll` requires `stretch` (the roll direction) and gets no smear.
- **Reach per kind**: `REACH = [2.45, 2.1, 2.7, 2.75, 2.3, 1.9, 1.25, 1.35]` in footprint radii (shot…speck); `DRIP_REACH = 3.9` below wall splats (37-38).
- **Face gather** (407-440):
  - Query blocks inside `reach = R·max(3.2, REACH + 1.4·sAmt + 0.3)`, then an AABB reject.
  - For each paintable face: `dn = (c−origin)·n`; skip if `dn > R` or `dn < −0.12`.
  - **Footprint radius `rr = √(R²−dn²)`**: sphere∩plane. This is how ink wraps corners and edges, and why ink reaches floors behind thin walls.
  - `lu, lv` are the face coordinates of the centre. Stretch is projected into face space: if the in-plane length l > 0.2, normalise and set `sa = sAmt·l`; otherwise no smear (roll falls back to the direction (1,0)).
- **CPU rasterisation** `_cpuSplat` (537-578), for each cell centre p relative to (lu, lv):
  - **Roll** (a straight band): `qa = |p·d| − 0.55r`, `qb = |p·d⊥| − 0.62r`, `sd = |max(q,0)| + min(max(qa,qb), 0) − 0.1r`; claim if `sd ≤ −0.03r`.
  - **Others**: if sa > 0, `a = p·d`, `s = a>0 ? 1+sa : 1+0.25·sa`, `p = p⊥ + d·a/s` (forward smear). Claim if `|p| ≤ 0.97·r·blobWobble(atan2(p.y, p.x), seed)`, with cell loop bound `r(1+sa)·1.5`.
  - **`blobWobble(a, s)`** (42-46) = `1 + .12 sin(3a+6.2831s) + .08 sin(5a+17s) + .05 sin(7a+41s) + .03 sin(11a+73s) + .018 sin(17a+29s) + .17 max(cos(a−37.7s),0)^28 + .12 max(cos(a−53.3s−2.1),0)^36`. The two pow terms are the "fingers".
  - **Newest wins:** `grid[k] = team+1`. `claimed += cellArea` for every cell that changes, including enemy cells, **walls and dead cells**. `counts` only move for live turf cells.
  - Radius ≤ 0.02 → no-op.
- **Examples:** a roller step (weapons.js:243) is `splat(p, 0.62, t, {kind:'roll', stretch:fwd})`, a ~0.8 × 0.9 m rounded rectangle. A splat-out (killing someone) paints 1.7 m at the victim, credited to the killer (actor.js:203).
- **Visual growth** (455-463, 603-631):
  - Timings: body duration `dur = 0.085 + min(0.22, 0.075R)` s (speck 0.05). Drips run `1.1 + min(2.2, 1.5R)` s with `dT = 1−(1−t)^2.2`. The body is finished at `tn ≥ 1.75`.
  - Growth is redrawn every frame as quads (MAX_QUADS 6000 per batch). `instant` skips it.
  - A still-growing splat of the other team that overlaps a new one finishes instantly, so visuals match "newest wins".
- **Fragment shader shapes** (66-213; hash `hsh(n) = fract(sin n · 43758.5453)`):
  - `kindShape` gives (rays, satellites, spatter, drips): shot 5/7/8/3, line 3/4/5/2, blast 7/9/10/4, bomb 10/12/14/5, trail 3/4/4/2, drop 2/2/0/1, roll and speck none.
  - **Body** grows from 40% to 100%: `mix(.4, 1, 1−(1−tn)^4)`.
  - **Rays:**
    - Length `r(.07 + (big?.5:.4)h³)`, base width `r(.055+.06h)`, bead at the tip; smooth-unioned with k = .06r.
    - Directions: stretched splats spread over `mix(2π, 2.5, 1.2sa)` around the travel direction; others are evenly spaced around the circle.
  - **Satellites:**
    - Land at `tn = .28 + .95h`.
    - Distance `r(1.1 + (big?1.05:.8)h²)`, radius `r(.028+.085h)`.
    - Streaked along their flight line; on walls biased 32% downward.
  - **Spatter:** appears at `tn ≥ .45+.95h`, distance `r(1.3+1.2h)`, tiny dots.
  - **Drips** (walls, fall > 0.3):
    - Count `min(6, n + ⌊1.2R⌋)`.
    - Start on the lower rim; length `c·.25r + r(.3+2.3h²)·fall·dT`.
    - Meandering stream plus a bulb at the head.
  - Alpha = `1−smoothstep(±1.5·fwidth, sd)`; output `(team, 1, tone, α)`.
- **Ripples** (464-468, 492-514):
  - One per impact cluster (R ≥ 0.15; suppressed if one started within 0.16 s and `0.55+0.6R` m). Parameters: amp `.0038+.0036·min(R,3)`, λ `.1+.05R'`, speed `.85+.35R'`, life `.55+.2R'`.
  - The table holds 24 slots. Priority is `amp/(1+.012d²)` (d = distance to camera); ripples beyond 38 m are dropped.
- **Droplets:** offline, landing FX droplets become real small splats, `clamp(size·2.4, .12, .45)`, which *do* claim turf. Online they are disabled (main.js:125-130).

## 4. Ink look (inkShading.js, levelMaterial.js)
- **Colour and shape:**
  - Team colour × `(0.93 + 0.13·tone)`; defaults are `#ff8a14` / `#2f5bff`.
  - The team border is crisp (smoothstep on team share).
  - The rendered edge sits at coverage 0.5. The atlas is reconstructed with a cubic B-spline close up, which gives an analytic height field and a meniscus lip that is taller while wet.
  - Where teams meet, the wetter (newer) ink rides over the older ink.
- **Surface properties:**
  - Clear-coat on ink; roughness 0.14 fresh → 0.26 dry; emissive glow 0.06.
  - Floors get a contact-shadow halo; walls get a thinner film plus a damp halo.
  - Gel micro-normal.
- **Swim wake** (levelMaterial.js:662-717), purely a normal perturbation:
  - Up to 4 swimmers × 12 trail points (uniforms `uWake[48]`, `uWakeB`, `uSwimH`, `uSwimF`).
  - Each segment sheds a ring: radius `.1+.95·age`, width `.075+.085·age`, life 1.15 s, amplitude .0135, carrier `cos(25x)`.
  - A mound over the body: amplitude `.05·presence`, `La = .3+.2·speed`, `Lc = .19`.
  - A bow ridge `.022·presence·speed`, 0.3 m ahead.
- **Port priorities:** gameplay needs only team colour and the blob edge. Gloss, lip, wake and ripples are nice-to-haves.

## 5. Gameplay queries
- **`sample(face, u, v)`** returns 0/1/2 with clamping (658-665). `sampleWorld` projects p onto the face first.
- **Face and (u,v) come from physics raycasts** (physics.js:34-71): hit block + slab axis k + sign give `faceId = b.faces[2k + (sign>0 ? 0 : 1)]`, and `u = (p−origin)·u`, `v = (p−origin)·v`. `skipGrates` is used for ink, shots, droplets and the camera.
- **Under the feet** (actor.js:348-354): the ground probe (centre ray plus 8 ring rays at footRadius 0.24, `WALKABLE = 0.68`) gives `groundTeam` = 0 dry, 1 own, 2 enemy, only while grounded.
  - `submerged = squid && grounded && own`; `onEnemy = grounded && enemy && !submerged`.
  - Squids ignore grates and fall through (physics.js:104-114, 164).
- **Wall climb** (actor.js:611-659):
  - Ray from `pos + 0.3` along the input direction, length `radius + 0.35`. The hit counts as a wall if |n.y| < 0.5 and as climbable if `sample − 1 == team`.
  - Attach when input·(−n) > 0.5; drop off when the ink runs out.
  - A second ray at `pos + 0.85` (length `radius + 0.45`) stops the climb at the ink line (`capped`).
- **Coverage** `coverage()` = `counts[t]/turfTotal`: floors only, live cells only. The judge picks the higher value; a tie is a coin flip (match.js:223-225).
- **Points and special gauge:** `actor.addTurf(claimed m²)` adds to `stats.turf`. The HUD shows `m² × pointsPerM2 (1.0)`. `special += m²`, capped at the weapon's `specialCost` (170-195), paused while a special is active and halved on death (actor.js:115-124, 192). Because `claimed` counts walls, painting walls fills the gauge but never helps coverage.
- **`regionStats(x,y,z,radius,team)`** (681-710): every 2nd cell on turf faces within 2.5 m of y, excluding dead cells; returns own/enemy/empty fractions. Used by bot heuristics.
- **Net event** (netmatch.js:107-111): `['s', x,y,z (2dp), R, team, seed (3dp), kind, stx,sty,stz, stretchAmt]`. Ghost projectiles are muted and never paint.

## 6. Stage format and shared rules
- **Layout object:**
  - `{id, bounds{minX,maxX,minZ,maxZ}, spawnPads[[x,y,z]α, [x,y,z]β], spawnBarrier 4.2, single[], half[], decor{lamps[[x,z]], palms, flags}}`.
  - Optional: `water`, `intro`, `art`, `envBoats`.
  - Pieces are built with `B`/`R`/`O` (mapkit.js:21-30). `OCT`/`ARC`/`OCTRAMP` exist but are unused by these four stages.
  - Pattern slots: 0-27 are shared (mapkit.js:9-13); Cargo owns 28 tarmac, 29 quay, 30 chequer.
- **Alpha spawns at −Z, Bravo at +Z.** Decor (lamps, palms, flags, pad visuals) never collides.
- **Spawn barrier** (actor.js:597-608): a vertical cylinder of radius 4.2 around the *enemy* pad, active while `y > pad.y − 1`, pushes you out. Nav blocks the same zone.
- **Water and out-of-bounds:**
  - There are no invisible walls. The sea surface is at y = −1.6.
  - Death happens when `y < −1.45` **and** `groundHeight(x, z, y+0.6) == −∞` (actor.js:332-336). Kelpline's trench floor (y = −2) is therefore safe.
  - Every stage is bounded by high back walls and the sea.
- **Prop colliders** come from `dressingFor(id)`: DRESSING or stage PLACEMENTS, mirrored. All are solid, uninkable, and make buried cells dead. Counts **(measured)**:
  - Tidewater: 82 plain.
  - Kelpline: 70 plain.
  - Halyard: 149 plain.
  - Cargo: 428 (116 plain, 144 roof, 45 rail, 123 perch; 424 turned oboxes).

**Stage summary (measured):**

| | Tidewater | Kelpline | Halyard | Cargo |
|---|---|---|---|---|
| bounds x / z | ±25 / ±44 | ±24 / ±48 | ±24 / ±46 | ±52 / ±55 (turned pier) |
| Alpha pad | (0, 2.2, −39.2) | (0, 3.2, −44) | (0, 2.4, −42) | (−25.008, 2.6, −35.715) |
| layout single / half | 3 / 30 | 3 / 34 | 4 / 29 | 3 / 91 |
| blocks incl. props | 145 | 141 | 211 | 613 |
| inkable faces | 285 | 307 | 259 | 365 |
| inkable area, all / walls (m²) | 8,895 / 3,151 | 9,938 / 3,790 | 7,781 / 3,424 | 10,820 / 3,855 |
| **live turf m² (cells)** | **4,353 (69,366)** | **4,800 (76,563)** | **3,208 (51,496)** | **4,760 (76,161)** |
| grid cells incl. walls / dead | 142,100 / 31,006 | 158,627 / 29,966 | 125,338 / 24,454 | 171,782 / 43,675 |
| water inside bounds (m²) | 64 | 0 | 1,003 | outside pier only |
| nav nodes (valid) | 4,154 | 4,602 | 3,224 | 4,263 |

## 7. Stages
Notation: `B x0..x1 y0..y1 z0..z1`, `R low→high w`. The `half` lists are Alpha's side; the mirror is implied.

### Tidewater (maps.js:28-100): 50 × 88 m plaza pier
- **Main deck** top 0. Structures: spawn deck 2.2, central tower 2.8. Water: two 4 × 8 m side notches, x 21..25 × z −14..−6 and the mirror.

**single:**
```
deck        B −21..21  −1.2..0  −44..44
tower       B −5..5    0..2.8   −5..5
tower cap   B −1.6..1.6 2.8..3.8 −.45...45
```

**half:**
```
side strips  B −25..−21 −1.2..0 −44..6 ;  −25..−21 −1.2..0 14..44
sea rails    B −25..−24.4 0..1.05 −43.4..6 ; same 14..43.4   (solid, inkable, jumpable)
back wall    B −25..25 0..3.6 −44..−43.4
spawn deck   B −9..9 0..2.2 −43.4..−35 ; R(−16,0,−39.2)→(−9,2.2,−39.2) w4.2 ; R(16,0,−39.2)→(9,2.2,−39.2) w4.2
parapets     B −9..−6.2 and 6.2..9  2.2..3.0  −35.6..−35
containers   B −22.2..−19.8 0..2.5 −33..−27 ; B −22.2..−16.2 2.5..5.0 −30.6..−28.2
kiosk        B 17.5..22 0..3.2 −40..−35
R platform   B 14..21 0..1.3 −30..−22 ; R(17.5,0,−16.5)→(17.5,1.3,−22) w3.6
crates       B −7.2..−5.8 0..1.4 −27.8..−26.4 ; B 4.4..5.8 and 5.8..7.2 0..1.4 −25.2..−23.8 ; B 5.1..6.5 1.4..2.8 −25.2..−23.8
divider      B −10.2..−9.2 0..3 −23..−13
planter      B 8..12.5 0..0.9 −18.5..−15
bench wall   B −17..−12.5 0..0.85 −20.2..−19.4
lane platform B −21..−14 0..1.6 −8..8 ; R(−17.5,0,−13.5)→(−17.5,1.6,−8) w4 ; crate B −18.4..−17 1.6..2.8 1..2.4
mid ramp     R(2.2,0,−12)→(2.2,2.8,−5) w3.6   (up onto the tower)
crates       B −10.4..−9 0..1.4 3..4.4 ; 1.4..2.8 3..4.4 ; 0..1.4 4.4..5.8
wall         B 9.5..13 0..2.4 −2.2..−1.2
```

### Kelpline Terminal (maps.js:112-182): 48 × 96 m container terminal
- **Heights:** ground 0; a 2 m dry-dock trench across mid (floor −2, below sea level but safe); grate bridges; central gantry deck 2.8. Its ±X steel sides are `noPaint`, so it can only be climbed from the front and back; railing props line those sides. No water inside bounds.

**single:**
```
trench floor B −24..24 −3..−2 −3..3
gantry deck  B −7..7 2..2.8 −7..7  noPaint ±X
gantry post  B −1.6..1.6 2.8..4.4 −1.6..1.6
```

**half:**
```
ground       B −24..24 −1.2..0 −48..−3 ;  trench wall B −24..24 −3..−1.2 −3.8..−3
pillars      B 5.4..6.6 and −6.6..−5.4  0..2  5.4..6.6
grate bridge B 12..16 −.15..0 −3..3 GRATE
trench ramp  R(−9,−2,2.2)→(−9,0,−3) w3  (out of the trench on your own side)
sea rails    B −24..−23.4 0..1.05 −47.4..−3 ; 3..47.4 ; B −24..−23.4 −2..0.2 −3..3
back wall    B −24..24 0..4.2 −48..−47.4
spawn deck   B −10..10 0..3.2 −47.4..−40 ; R(−18,0,−43.4)→(−10,3.2,−43.4) w4 ; R(18,…)→(10,…) w4
parapets     B −10..−7 and 7..10 3.2..4 −40.6..−40
yard boxes   B −20..−17.6 0..2.6 −36..−30 ; B 12..18.1 0..2.6 −33..−30.56 ; B 12.6..18.7 2.6..5.2 −33..−30.56
crates       B −4..−2.6 0..1.4 −32..−30.6 ; B 2.6..4 0..1.4 and 1.4..2.8 −29..−27.6
side deck    B −24..−15 0..2 −22..−8.6 ; R(−19.5,0,−29)→(−19.5,2,−22) w4 ; B −24..−23.6 2..2.95 −22..−8.6
catwalk      B −15..−6 1.85..2 −10.6..−8.6 GRATE  (joins the central ramp)
deck crate   B −18.6..−17.2 2..3.2 −16..−14.6
low walls    B −11..−6 0..1 −20..−19.4 ; B 4..9 0..1 −13.6..−13
planter      B −3..1 0..0.8 −23..−20.5
mid boxes    B 15..21.1 0..2.6 −20..−17.56 ; B 9..11.44 0..2.6 −26..−19.9 ; wall B 16..19 0..2.2 −9..−8
crate        B −14..−12.8 0..1.4 −8..−6.8
central ramp R(−4,0,−16)→(−4,2.8,−7) w4  (onto the gantry deck)
```

### Halyard Marina (maps.js:204-277): 48 × 92 m marina with a moored car ferry
- **Layout:** plank "docks" at deck height 0 (all static: nothing bobs) around 1,003 m² of water in 8 basins.
  - Squid-only gaps of 3.5–5.5 m: fuel dock ↔ boatyard (x 4.5..10), long pier ↔ ferry end (x −19.5..−16).
  - Kids cross via the gangway, the plank and the boardwalk.
  - Alpha's long pier runs straight into Bravo's yard strip at the z = 0 seam (the beacon is cover there).

**single (ferry):**
```
hull        B −16..16 −1.9..1.1 −5..5
car deck    B −16..16 1.1..1.3 −5..5   (top 1.3; end car decks + 1.7 m side corridors)
cabin       B −6.5..6.5 1.3..3.8 −2.9..2.9   (roof = sun deck 3.8)
wheelhouse  B −1.5..1.5 3.8..5.2 −1.6..1.6
```

**half:**
```
quay         B −24..24 −1.2..0 −46..−31 ; back wall B −24..24 0..4.6 −46..−45.4
terrace      B −8.5..8.5 0..2.2 −45.4..−38.5 ; spawn B same 2.2..2.4 ; parapets B −8.5..−4.6 and 4.6..8.5 2.4..3.15 −39.1..−38.5
grand stair  R(0,0,−32.4)→(0,2.4,−38.5) w6
boathouse    B 14.5..22.5 0..3.2 −45.4..−40.6 ; kiosk B −22.2..−17.4 0..2.8 −44.6..−41.2
fuel dock    B −4.5..4.5 −1.2..0 −31..−8.6 ; fuel hut B −1.7..1.7 0..2.7 −22.5..−18.8
gangway      R(0,0,−8.8)→(0,1.3,−4.95) w3.4 thin .22  (onto the ferry side corridor)
long pier    B −24..−19.5 −1.2..0 −31..0 ; finger B −19.5..−12.5 −26.4..−25.2 ; boardwalk B −19.5..−4.5 −12.4..−10.4
houseboat    hull B −17.6..−12.4 −1.8..0.7 −23.4..−14.4 ; cabin B −16.6..−13.4 .7..2.9 −21.4..−16.2 (roof squid-only)
             R(−19.7,0,−18.8)→(−17.35,.7,−18.8) w1.6 thin .18
beacon       B −23.8..−21.4 0..2.4 −1.2..1.2
boatyard     B 10..24 −1.2..0 −31..−7 ; strip B 19.5..24 −7..0 ; walkway B 4.5..10 −26..−24
tug          hull B 14.5..20.5 0..2.6 −24..−13 ; house B 15.8..19.2 2.6..4.3 −20.4..−17.4 ; R(17.5,0,−7.6)→(17.5,2.6,−13) w2.2
ferry plank  R(19.7,0,−3.6)→(15.85,1.3,−3.6) w2 thin .2
bulwarks     B −16..−1.8 and 1.8..16  1.3..2  −5..−4.6   (open at the gangway)
sun stair    R(12.6,1.3,−1.9)→(6.5,3.8,−1.9) w2
```

**Required-cover props** (colliders, props-marina-dock.js; all mirrored):
- fuel pumps 0.8 × 1.25 × 0.8 at (±3.5, −13.8)
- keel blocks 1.8 × 1.2 × 2 at (11.9, −10.8)
- quay crates 2.2 × 1.2 × 1.6 at (−11.7, −34.4) and (11.5, −35.6)
- dock box at (−23.1, −7.5); pump-out (2.2 m tall) at (−22.7, −19)
- travel-lift legs at (13.6, −29); dinghy trailer 3 × 1.5 × 3.8 at (22.1, −27.7)
- ferry locker and cargo on the car deck at (11.75, 1.3, 2.15) and (14.2, 1.3, 0.4)
- The marina pontoons at x > 24 are scenery outside the arena.

### Cargo Terminal (stages/cargo/layout.js): turned pier
- **Frame:** authored in a local frame (x across the pier, z along it), then **turned ROT = 35° about world Y**: `toWorld(x,z) = (x·cos + z·sin, −x·sin + z·cos)`, the same as `CFrame.Angles(0, rad(35), 0)` (37-54). Boxes become oboxes with rotY 35°.
  - The two `keep` hatch blocks stay world-aligned, so they sit askew on the pier.
  - The mirror commutes with the turn.
- **Footprint:** the local pier is x −32..32 × z −48..48.
- **Heights:** yard 0; hatch covers 1.2 / 2.4; stack plateau and spawn 2.6; second tier 5.2 (squid-only); crane steel 17–24.5 (perch).
- **Containers** (84-96): `box(x0, z0, len, tier)` = B `x0..x0+2.44`, `y 2.6·t..2.6(t+1)`, `z0..z0 + (6.06 | 12.19)`. `boxX` runs along x.
- **Stairs:** `stairZ(x, zLow, zHigh, y0, y1, w)` = a ramp plus 3 rail colliders per side (0.12 thick, height = the step's rise + 1.0).
- **`slotSides`** (59-81): container sides facing a gap < 0.45 m (≥ 90% covered) get `noPaint`.

**single:**
```
landing      B ±16.16 −1.2..0 −7..7
hatch-lower  B ±5.4 0..1.2 ±3    (keep)
hatch-upper  B ±2.2 1.2..2.4 ±1.6 (keep)
```

**half** (all slabs y −1.2..0):
```
base apron  x ±16.16 z −47.4..−31.6 ; lane x ±6 z −31.6..−7 ; 4A slab x 6..16.16 ; reefer slab x −16.16..−6 (same z)
aprons      x 16.16..24 and −24..−16.16  z −41..0  (outer sea walls noPaint)
corners     gate x 16.16..20.6 z −47.4..−41 (water slot x 20.6..24) ; reefer x −24..−16.16 z −47.4..−41
wing        x −29.5..−24 z −46.4..−22 ; x −32..−29.5 z −42..−27
bulge       x 24..30 z −8..8 ; shoulders O(25.5, ∓9.5, 8.485×4.243, y −1.2..−.1, ∓45°)
back wall   B ±24 0..4.8 −48..−47.4 ROOF
ops/spawn   B ±9 0..2.4 −47.4..−39.4 ; deck B ±9 2.4..2.6 same (sides noPaint) ; parapets B −9..−3.4 and 3.4..9 2.6..3.4 −40..−39.4
ops stair   R(0,0,−32.8)→(0,2.6,−39.4) w6.8 (+rails)
gate islands B 12.4..14.4 and 18.6..20.6 0...18 −45.6..−39.2
reefer yard boxX(−23.6,−47.3,20,t0,t1) ; boxX(−17.44,−47.3,20,t0) ; box(−28.9,−45.8,20,t0,t1) ; box(−28.9,−39.6,20,t0)
4A (x0 6/8.54/11.08/13.62):
  r0 stair x7.22 z−31.6→−25.3 w2.3 ; 40' z−25.3 ; 20' z−13.01
  r1 40' z−31.6 + 20' t1 z−31.6 ; 20' z−19.31 ; stair x9.76 z−6.95→−13.25
  r2 40' z−31.6 ; 20' z−19.31 ; 20' t0+t1 z−13.15
  r3 40' t0+t1 z−31.6 + 20' t2 z−31.6 (ROOF, all sides noPaint) ; 20' t0+t1 z−19.31 ; 20' z−13.15
Reefer rack (r0 −8.44, alley −10.44..−8.44, r1 −12.88, r2 −15.42):
  r0 stair x−7.22 z−31.6→−25.3 ; 40' z−25.3 ; 20' z−13.01
  catwalk B −10.44..−8.44 2.45..2.6 −25.3..−6.95 GRATE
  r1 20' z−31.6 ; 40' z−25.44 ; stair x−11.66 z−6.95→−13.25
  r2 20' t0+t1 z−31.6 ; 40' z−25.44 ; 20' t0+t1 z−13.15
lane cover  trailer B 1.6..4.04 1.35..3.95 −28.6..−22.54 (squids slip under) ; 20' box x2.6 z−15.2 ; boxX x10..16.06 z−3.4..−.96
apron cover hatch B 17.2..20 0..1.2 −27..−20 ; 20' box x−21.42 z−29
```

- **Props** (props.js, placements 1741-1845):
  - **Crane K7 at the origin**, turned 35°: legs are roof colliders 1.5 × 17 × 1.9 at local (±21, ±6). Bogie runs 1 × 1.2 × 7.2 are low cover. The overhead steel is **perch** (walkable, never inked): portal beams 18.6, tie beams 18, girders 20.4, walkways 17.08 / 18.6, trolley 21.6, cab roof 18.4, machinery house 24.5 (512-536).
  - **Ships** alongside at local (±27.5, ∓14), off-limits roof colliders.
  - **Other cover:** reach stacker, tractor, chassis, straddle carrier (roof legs, perch top), cages (`rail`: see-through), bollards 0.77 m, light towers, kiosk, gate booths.

## 8. Minimap (game/minimap.js) and thumbnail
- **Canvas:** 7 px/m, e.g. Cargo 728 × 770.
  - Projection: `cx = (maxX−x)·7`, `cy = (maxZ−z)·7`, i.e. Alpha's view with up = +Z. Both axes flip for team 1 (70-78).
- **Base layer**, rebuilt per layout and viewer side (81-248):
  - Rasterise every solid block's top (skip hidden roof/perch blocks above 3 m) into per-pixel height, block and normal.
  - Colour: the block's sRGB colour lifted toward paper `(242,236,222)` by 0.52 (dusk `(236,214,196)`; hidden blocks 0.35 then ×0.78). Grates are `(150,162,176)` hatched.
  - Shading:
    - luminance `.9 + clamp(.035h, −.14, .16)`
    - hillshade `1 + 1.6·n·L` with L = (−.62, −.78)
    - cast shadows marched 3–27 px at 0.11 m/px
    - contact AO, plus a dark rim where the surface drops > 0.3 m
  - Sea: gradient `(36,104,170)`→`(62,146,206)` with swell and foam. A 5 m grid at α .07.
- **Pixel→cell table:** for each turf face (higher faces overwrite), store the base cell, bilinear fractions (bytes) and neighbour steps.
- **Ink layer** (259-333):
  - Redrawn when `paint.version` changes, at most every 0.15 s, split over 3 frame bands.
  - Per pixel: bilinear weight per team, argmax team, `α = smoothstep(.34, .62, f)`.
  - Emboss: the lit top-left rim gets +150; the far rim ×(.94 − .32·dark).
  - Newly flipped pixels flash white (α 170) and fade over 0.45 s.
- **Overlays:**
  - Spawn pads: circle radius 0.62 × 4.2 m, team fill α .28, `#15121c` + white strokes, inner dot.
  - Transient FX: slam/bomb rings, super-jump crosshair (3 s), respawn ring, splat ✕ (1.6 s), tempest clouds, blinking bombs.
- **Player pins** (main.js:1064-1074; drawn by the HUD): every alive actor; enemies are hidden while swimming; the local pin rotates with yaw.
- **mapThumb.js:**
  - SVG 344 × 160. Svg x = z (Alpha on the left), svg y = `(maxX−x)·s`.
  - Blocks are drawn in order of top height. Ground is cream; raised tops blend to white by top/5; grates and ramps get patterns; containers keep their colour.
  - Shadow offset `1.2 + .35·top` / `.45·top` at α .28. Five blob splats plus a ring at each spawn.

## 9. Nav (game/nav.js)
- **Grid:** 1 m over the bounds.
  - Per cell, one node per distinct walkable top (dedupe within 0.15 m). Tops come from solid blocks with `axes[1].y ≥ 0.6`, excluding roof, rail and noNav.
  - Kept only if clear: probes at +0.32 / 0.8 / 1.4 m, centre plus 8 points on a 0.46 m ring (16-53, 86-99).
- **Zone:** a node within 4.8 m of a pad and above `pad.y − 1` gets that team's zone. A* never enters the enemy zone.
- **Edges** over 8 neighbours:
  - **walk** if |dy| ≤ 0.5 (diagonals need both orthogonals); cost = distance.
  - **jump** if 0.5 < dy ≤ 1.25 (orthogonal only); cost + 2.5.
  - **drop** if −3.4 ≤ dy < −0.5; cost + 0.8.
- **Pruning:** keep the largest undirected component.
- **`nearest`:** ring search up to 3 cells, with dy weighted ×2.5.
- **A\*:** binary heap; heuristic = horizontal distance + 0.5·|dy|; maxIter 6000; `edgeType` tells bots when to jump or drop.
- **Not in nav:** no swim or climb edges. Bots only take kid routes across Halyard's gaps.

## 10. Roblox port notes

### Units and geometry
- Coordinates port 1:1 (both engines right-handed, Y-up); multiply by one scale factor S. S ≈ 3.5 studs/m makes the 1.45 m kid about R15-sized, and a 0.25 m cell ≈ 0.875 stud.
- Keep all ink and nav math in metres: convert studs→m at the module boundary so every constant in this report and in config.js stays valid.
- **Build geometry from data, not by hand.** Export the final `level.blocks` from the JS in Node (layout + mirror + Cargo turn + props + auto-noPaint), the same way I did: an in-memory import hook maps `three` to `vendor/three`, and `PropKit` runs headless. Emit a Luau data module, and have a Studio build script bake Parts from it:
  - box / obox → `Part`, `CFrame.new(c) * CFrame.Angles(0, rad(rotY), 0)`, Size = 2·half;
  - ramp → `CFrame.fromMatrix(center, side, n, s)`, Size = (width, thick, len + 0.6).
  - Put blockId and flags in attributes.
  - Rebuild the face and grid tables in Luau from the same data (port `_buildFaces`, `_faceHidden`, `_initGrid`); never derive them from Parts.
  - Hand-building would break mirror symmetry, the 35° turn and face/grid parity.
- **Collision groups:**
  - Solid: kids + squids + shots.
  - Grate: kids only. Shots, ink and camera exclude it via RaycastParams.
  - Rail: kids only, not raycasts. Standing on the top needs controller help.
  - Roof: collides, plus a slide-off rule when the ground part has the roof attribute.
  - Perch: walkable, not inkable.
  - Prop colliders: invisible CanCollide Parts, CanTouch off.
  - Spawn barrier: a tall r = 4.2 m cylinder per team, set to collide only with the enemy team's group.
- **Water:** a visual Part plane at −1.6 m (CanCollide / CanQuery off). Avoid Terrain water, which triggers Humanoid swimming. Kill on the server with the original rule (`y < −1.45` and a downward raycast finds no deck), not with touch volumes, so the trench stays safe.

### Ink rendering options (8 players, mobile + PC)
- **(a) EditableImage pages on generated MeshParts**
  - Setup: create 1024² images (`AssetService:CreateEditableImage`); port the shelf packer. Show the pages via `MeshPart.TextureContent` on one EditableMesh-built overlay mesh per page.
  - Page budget:
    - At 8 px/m, 7.8–10.8k m² of inkable area ≈ 0.5–0.7 M px ≈ 1–2 pages (4–8 MB).
    - At 16 px/m it is 3–4 pages (12–16 MB).
  - Pros: organic splats, exact blob shape, cheap per splat (write only the dirty rect with `WritePixelsBuffer`; a 1 m splat at 16 px/m ≈ 2.3k px).
  - Cons: client-only (paint locally from replicated events), a per-device memory budget where allocation can fail on low-end mobile, and more engineering.
  - Texture alpha on a MeshPart shows the part's Color rather than what is behind it, so bake the base surface into the page. Check whether Decal / Texture / SurfaceAppearance accept EditableImage content in your API version; if they do, a see-through overlay on the ordinary Parts is simpler.
  - Skip the growth animation, wet gloss and wake, or fake them with short-lived VFX.
- **(b) Pooled Parts per cell**
  - Scale: 0.25 m cells are 51–77k turf cells per stage, impossible as Parts. At 1 m cells it is still about 8k with walls. Greedy merging per face gives ~1–3k Parts but churns constantly.
  - Visuals are blocky squares, not the original's look. Parts created by the server replicate expensively.
  - Verdict: prototype or debug view only.
- **(c) SurfaceGui / ImageLabel stamps**
  - Setup: one SurfaceGui per inkable face (260–365 faces), with rotated, team-tinted splat images, ZIndex = order (newest on top). Edges wrap via per-face `rr` plus ClipsDescendants.
  - Pros: simple, works on every device, and artist splats can look great.
  - Cons:
    - Stamp count grows without bound, roughly 5–10k per match.
    - Needs pruning: delete a stamp once the grid shows all its cells overwritten.
    - UI overdraw on mobile.
    - Soft-edged overlapping stamps show seams.
    - The visual edge differs from the gameplay edge unless the grid rasterises the same mask.
- **(d) Hybrid (recommended, with (a) as the visual layer and (c) or coarser pages as fallback)**
  - This is the original's own online design: the server owns a CPU grid identical to §2 (0.25 m, u8 per cell, dead mask, counts; ≤ 172 KB) and runs `splat()` in Luau with native codegen and buffers. A shooter splat touches ~100–400 cells and a bomb a few thousand, so the server cost is negligible.
  - **Server:** validates the impact, runs `splat`, credits the player (points = m² × 1, special gauge; walls count), updates the coverage counts, and appends a compact event. Pack ~16 B per splat (int16 pos, radius, team, seed u16, kind, int8 stretch dir + amount), batch per Heartbeat on a *reliable* RemoteEvent. That is about 2 KB/s at ~100 splats/s.
  - **Clients:** apply the same events to a local grid replica (swim, climb and enemy-ink feel with no latency) and paint visuals.
  - **Own shots:** apply immediately on the client, as the original owner does.
  - **Integrity:** the server resyncs with per-face hashes every ~5 s. Late joiners get a 2-bit-per-cell RLE grid snapshot (≤ 43 KB raw), and their visuals are rebuilt from cells with the minimap's bilinear-threshold field.
  - **Server surface queries:** raycast → Part → blockId, face from the normal (`k = argmax|n·axis|`, sign, `faces[2k + (sign>0 ? 0 : 1)]`), u/v by dot products. Use them for enemy-ink damage, swim-speed validation and climb validation. Judge coverage from the server's counts only.

### Minimap and nav
- **Minimap:** a client EditableImage (≤ 1024, e.g. 728 × 770) refreshed ≤ 6 Hz from the grid replica with the precomputed pixel→cell table. Pre-render the base layer (it can be exported from the original). Draw pins as UI. Thumbnails: rasterise the SVG to PNG assets.
- **Nav:** port NavGraph (~200 lines; ~3–5k nodes, built at server start or precomputed and shipped as data). It keeps the jump (≤ 1.25 m) and drop (≤ 3.4 m) semantics, spawn-zone blocking, `edgeType` and `nearest` that the bots rely on. PathfindingService would need modifier volumes for grates, rails, roofs and spawn zones, gives no control over drop height or ink-aware costs, and adds async ComputeAsync overhead for 6+ bots; use it only as a fallback.
