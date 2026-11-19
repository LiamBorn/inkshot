# 10-27 polish: NewCrossHair (crosshair piece) — CHANGES

What: a "New" style in `MatchHud.Screens.CrosshairRig` (config `CrosshairConfig.New`) that draws the Figma
**NewCrossHair** (1308:2) for every gun (D38) with the H1-H11 motion of `PLAN.md` §16 and the numbers of
`preview/src/final.js` "NEWCROSSHAIR". The switch is the template's `Screen.Crosshair` attribute `CrosshairStyle = "New"`
(the lead's FinalV2 draft has it; "Rig" = today's per-class rig, "Classic" the old reticle). The live kill switch is the
attribute `NewStyle = false` on the CrosshairRig module. Without "New" nothing changes and no NewCrossHair part is made.
GameplayScreen needed no change: it feeds the same Step / Shot / Hit / SetGauge / SetPose / Render / Reset.

## Pushed (Studio WIP, all checksum-verified; exact copies in `after/`)

| Script | before (bytes checksum) | after (bytes checksum) | how |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.CrosshairConfig` | 15610 3619421187 | **22341 3293813074** | multi_edit, 2 edits (`tools/config_edits.json`) |
| `…MatchHud.Screens.CrosshairRig` | 80150 2054044846 | **112704 1398296116** | multi_edit, 18 edits in 3 calls (`tools/rig_edits_a/b/c.json`; each step compiled and matched its expected checksum) |
| `ServerStorage.Tests.Hud.CrosshairRig.spec` | 76728 808432163 | **76951 3387523851** | multi_edit, 1 edit (renamed to a dot-free name for the edit, renamed back) |
| `ServerStorage.Tests.Hud.CrosshairNew.spec` (new) | — | **42647 358391063** | multi_edit placeholder `CrosshairNewSpec`, renamed, source pushed via the 8891 server (checksum matched) |

Checksum = `(h*31+byte) % 2^32`. `tools/hunks.py before after out.json` regenerates the edit lists (re-apply after an
InkSync). Rollback: the template's `CrosshairStyle = "Rig"` (or `NewStyle = false` on the module, live); code rollback =
`build/polish/before/` copies of the three files.

## The rig ("New" frames only)

- **Parts** (made at bind for a New box, else on the first New frame; hidden until drawn; all under the ink arc's
  ZIndex): `NewRing` (69 px picture, white at 48 %), `NewRingHalfR/L` (clipping frames + the ring picture with a hard
  `UIGradient` "Sweep": the land's clockwise draw), `NewRingBoost` (a native 2 px UIStroke ring over the picture for the
  opacity the 48 % art can't reach: hostile 75 %, hit flashes to 100 %; `1-(1-0.48)(1-boost)`), `NewTick1..16` (Segs: the
  sniper charge / rocket re-arm), `NewDot` (19 px), `NewLineTL/TR/BR/BL` (31 px pictures), `NewBurst1..2` (native ink
  rings), `NewDrop1..16` (round ink frames with a dark 1.4 px UIStroke). Placed with **Scale** of the 200 px box
  (sub-pixel), tinted with the rig's colour (`d.Color`: look colour → hostile red → splat red → hit tints).
- **Spots** = the import's (`Drafts.NewPolishedHUDScreen_Import`, 0.00 px): line pictures at (±177, ±56) + (0.15, 0.15)
  (their baked edge), ring / dot pictures at (0.25, 0.25), the ring stroke's centre (-0.05, -0.05).
- **Spread factor** k = the class's eased rest (Rifle 1, Pistol .85, SMG 1.1, Shotgun 1.3, Sniper 1, Explosive 1) +
  bloom (`Gap/max(Max,1) × Grow`) + kick (`Kick/style Kick × Kick[class]`) + `Pop/100`; × lerp(1, 0.5, aim) (aim = the
  zoom eased over 0.15 s); hit pinch 14 % (0.05 in, 0.11 out); floored at **0.45**. Line centre = (sx·177·k, sy·56·k),
  lerped to the diamond (±52, ±52) by w (splat: 0.09 s quart in, hold to 0.22, back-out(1.8) 0.33 s; sniper: also
  `1-(1-easeOut(charge))(1-w)`).
- **H1 land** on the first frame, after Reset, after being hidden (pose Shown false), and when the HUD's reticle entrance
  starts (pose scale < 0.5: Intro / Reland): the ring **draws itself clockwise from 12 o'clock** over 0.3 s (cubic out),
  the dot pops 0→1.3→1 (0.2 s from +0.1 s), the lines fly in from ×1.6 (back-out 1.4, 0.32 s), 0.04 s apart (TL, TR,
  BR, BL), fading in over 0.1 s. Reduced motion: no land.
- **Shot**: dot ×1.25 (0.08 s), ring ×1.03 (0.1 s). **Hit**: pinch + ring flash (hit 0.16 s, head 0.1+0.2, kill
  0.25+0.2); headshot dot ×1.7 (0.22 s). **Splat**: diamond, ring ×1.3 (0.3 s), dot ×1.4, the native ring +1 px, an ink
  ring (gauge colour) r 68→118 over 0.42 s (width 6→2.4, 0.95·(1-u²)) and 8 droplets (2 per line off its diamond spot,
  ±30° of the outward diagonal, InkSplat.drops/drop at ts 1.6, gravity 420). Droplets fade out within 4 px of the arc
  (H11: nothing crosses it). Bursts draw only while no fade owns the screen; none with reduced motion.
- **Switch**: no crossfade, no pull: the lines shrink in place to 20 % (0.08 s, fading), grow back (back-out 1.6,
  0.22 s); the rest eases to the new class's after 0.08 s (30/s up, 14/s down).
- **Squid**: everything but the arc dims to 30 % (tau 0.04 s); the Sim's tilt turns the parts and the arc.
- **H9**: sniper ticks (16, clockwise from 12, r 29.2, the Brackets' gold flash + grow at full); rocket: ring at 45 %
  while unloaded, ticks refill over ArmTime, then a ×1.15 pop.
- **Ink arc**: `arcPlace` adds `_arcShift` = `New.ArcOffset` (19.91, 3.11) on New frames (zero otherwise: the Rig is
  bit-identical): pictures, crops, pivot, ends, meniscus, bubbles all move together; it keeps full strength.
- **Root scale** in New = box px / 200 (the HUD's entrance scale and per-shot/hit/splat kick don't scale it: H1-H5
  replace them, and they would move the arc); the reload's ready pop (×1.12) moves to the ring. No hit ticks.
- **Settings**: colour ✓, Dot × the dot, Length × the line pictures (0 hides), Width × the ticks' width, Stroke /
  Stroke Transparency → the ticks' back layer. Not mapped (baked in the pictures): the ring / line stroke widths, their
  glow and dark edge.
- `Inspect().New` = { On, K, Diamond, Ring, RingOpacity, Dot, Alpha, Aim, Rest, Lines = {Name, X, Y (upright design px),
  K, Length, Alpha}, Land (0..1), LandAt, Ticks, Bursts, Drops, ArcOffset } (nil when off); `Inspect().Arc.Offset`;
  `CrosshairRig.newStyleOn(box)`.

## Deviations from the brief / plan (all deliberate)

- Land: the **true clockwise draw** (two clipped halves) instead of the ×0.6→1 scale + fade fallback: it is what the
  plan's videos show (final.js H1) and, unlike a fade, still plays while a screen fade owns the transparencies.
- Ring hit flash uses final.js's timings; the colour flash keeps the rig's HitTint holds (a little longer).
- k floor 0.45 (H11): an aimed pistol (0.425) and aimed pinches stop at 0.45.
- Sniper full charge flashes **gold** (the brief / the Brackets) where PLAN H9 says white.
- Lines dim to 50 % while reloading (today's ArmAlpha rule); the HUD feedback kick doesn't scale New (above).

## Specs (Edit, filtered)

- `Hud/CrosshairNew` (new, 17): config numbers; the switch (box attribute + module kill switch, live both ways; parts
  made at bind); rest spots / class rests / box scale; bloom + kick; aiming; hit pinch + flash + headshot; splat diamond,
  ring pop, ink burst, no crossing; switch (k ≥ 0.45, inner ends ≥ 3 px outside the arc band 35-59 × |y|<46, no
  crossfade, no pull); squid (dim, lines + arc turned, arc full); arc offset only in New; no hit ticks; sniper / rocket;
  land triggers (first frame, Reset, hidden→shown, entrance once, reduced); `still` writes no transparencies; settings;
  GameplayScreen on the FinalV2 draft (New) and on the live template (follows its attribute: "Rig" now, "New" after the
  swap, none for "Classic"). **17 passed, 0 failed, 0 skipped.**
- `Hud/CrosshairRig`: `hudCopy` now pins `CrosshairStyle = "Rig"` on its copies ("Classic" for the rollback) so the
  per-class checks hold after the swap (today its V1 template already says "Rig"). **43 / 0 / 0.**
- `Hud/HudPolish` **22 / 0 / 0** (its Classic rollback copy included); `Hud/CrosshairSettings` **19 / 0 / 0**.

## Owed (live)

- **Visual check**: Studio wasn't drawing during this session (screen locked / background: captures failed, tweens didn't
  advance), so nothing was looked at. Run `crosshair/preview.lua` with Studio in front: the clockwise draw (the
  UIGradient sweep direction on the two halves), the boost ring over the art, the burst + droplets, the squid tilt, sizes.
- Playtest: land at match start and at a respawn, splat burst in team ink, switch, RMB aim, squid + arc, sniper charge,
  RPG re-arm; the HUD's fade (`still`) around a respawn.
- The Settings panel's crosshair preview (`MatchHud.Screens.CrosshairPreview`, not this piece's file) builds its rig on
  a box without `CrosshairStyle`, so it still shows the per-class rig; giving its holder `CrosshairStyle = "New"` (when
  the HUD is New) would match.
