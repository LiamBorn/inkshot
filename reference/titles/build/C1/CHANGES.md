# C1 looks: changes (2026-10-12)

Helper C1 (titles build, wave 2). Seven Set 1 look modules ported line by line from `preview/src/tags.js`, plus one
spec. Nothing else was touched (core checksums unchanged: TitleMath 674900912, TitlePainter 1980018061, TitleShapes
1649137311, TitleText 3682972233, TitleRender 80174023).
Local copies: `src/Looks/`, `specs/`. `install.lua` is a copy of B1's HTTP installer (port 8864). `preview.lua` is a
dev-only zoomed preview (not installed). Checksum = (h*31 + byte) mod 2^32; "before" is "new" for every script.

| Script | Final checksum | Local copy |
|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.UI.Titles.Looks.BubblegumPop` | 1100680308 | src/Looks/BubblegumPop.lua |
| `…Looks.TidalWave` | 1707380563 | src/Looks/TidalWave.lua |
| `…Looks.ToxicOoze` | 4119331170 | src/Looks/ToxicOoze.lua |
| `…Looks.Inferno` | 3057621729 | src/Looks/Inferno.lua |
| `…Looks.Glitch` | 3974032764 | src/Looks/Glitch.lua |
| `…Looks.HoloFoil` | 3491799644 | src/Looks/HoloFoil.lua |
| `…Looks.CosmicOrbit` | 715334886 | src/Looks/CosmicOrbit.lua |
| `ServerStorage.Tests.Titles.Looks1.spec` | 3338795026 | specs/Looks1.spec.lua |

## Fonts
FredokaOne (Bubblegum, Tidal), LuckiestGuy (Toxic), Bangers (Inferno), BuilderMono Bold (Glitch), BuilderSans
ExtraBold (HoloFoil), BuilderExtended Bold (CosmicOrbit). All seven family paths measured fine with
GetTextBoundsAsync; no fallback was needed.

## Where the port differs from engine.js (and why)
- **Bubbles** (Bubblegum, Toxic): the tinted Bubble art also tints its rim, so a white `Sh.ring` rim (0.75) is drawn on
  top, as engine.js strokes it.
- **HoloFoil glints**: a white core copy of the Diamond art (0.4 x 0.6 size, 0.85) restores engine.js's white core.
  The sheen band partly left of the name (pos -0.14..0) starts at 0 with the alpha it has there (TitleText: pos < 0 = off).
- **TidalWave foam**: core every ~0.3 em (6-12 segments), the blue under-stroke every other point; the core is opaque
  `#e6f1f8` (white 0.8 over the band) so overlapping round caps don't bead at the joints.
- **Glitch scanlines** are inside the fill: a vertical triangle-wave stripe gradient (19 stops, 0.12 em period) scrolled
  by `Offset`. The Scanlines texture can't be clipped to the text (it would stripe the background too). The dark backing
  copy is `SetShadow(0, 0, #05040c, 0.55)` (hidden while sliced, like a band of the off-screen canvas would show it).
  Slices are 5 bands only during bursts (`SetSlices(nil)` otherwise); bands drop the 0.04 em tracking (TitleText).
- **Gradient rate**: TitleText rebuilds every letter's ColorSequence when a fill's Shift/Offset changes, so TidalWave's
  water scroll, Inferno's offset/glow flicker and Glitch's scanline scroll are stepped at 15 Hz; HoloFoil's shift is
  rounded to 1/400 period (the camera turn still updates it at once).
- **CosmicOrbit streak**: the gradient stroke is 6 round-capped segments fading violet -> white.
- **Inferno Rig** (PLAN §3.1 #06): an Attachment `TitleEmbers` on HeadTop's part at HeadTop + 1.05 studs (the
  billboard's bottom edge) with a ParticleEmitter (Rate 10, Lifetime 1.3, Speed 1.5-2.5 up, Spread 25, Size 0.08 -> 0,
  #FFE27A -> #FF3A12, LightEmission 1, Drag 1, SoftDot texture). While it runs, `State.rig` hides the 2-D embers.
  Not seen live (no playtests allowed); the spec covers make / cleanup.

## Visual check
Zoomed captures (Size 32 under a 2.45 UIScale, `preview.lua`) vs `media/stills/tag_<Id>.png` at t = 5.4 and entrance
strips (t 0.05 / 0.15 / 0.3 / 0.5 / 0.8 / 1.2) vs full-res video frames (scene t = tag t + 0.8): effect positions,
seeds (GoldVolt-style hash), letter motion, Glitch's "&iam" swap and bursts, HoloFoil's foil (with the video's
cam = 0.6 sin(0.7 x scene t)) all land on the video's pixels. Two things that are NOT the looks:
- **UIStroke caps at ~12 rendered px** (measured: thickness 12/16/24/32 draw the same, also under UIScale). In game at
  Size 32 every glow here is <= 10.2 px, so it's fine; zoomed previews (and B1's TitlePreview at Size 78) clip the
  wide outer glows.
- The whole title sits ~2 px (Size 32) higher than the stills; B1's FreshInk shows the same offset in the same preview.

## Budget (Size 32, peak pooled GuiObjects; per-step = best of 8 interleaved 300-step rounds, 30 Hz)
| Look | "Liam" | "Splatter" (8) | Row 22 | ms/step Liam / Splatter / Row |
|---|---|---|---|---|
| GoldVolt (reference) | 66 | 67 | 36 | 0.155 / 0.157 / 0.049 |
| BubblegumPop | 45 | 65 | 43 | 0.068 / 0.078 / 0.041 |
| TidalWave | 52 | 73 | 50 | 0.143 / 0.220 / 0.122 |
| ToxicOoze | 46 | 66 | 35 | 0.055 / 0.057 / 0.029 |
| Inferno | 54 | 74 | 33 | 0.158 / 0.190 / 0.077 |
| Glitch | 56 | 76 | 47 | 0.096 / 0.132 / 0.071 |
| HoloFoil | 20 | 20 | 13 | 0.094 / 0.095 / 0.062 |
| CosmicOrbit | 46 | 46 | 27 | 0.088 / 0.088 / 0.044 |

## Specs
`Titles/Looks1` (6 tests: loads, 10 s Preview sweep x 2 names within 80, Row sweep + Lite, Destroy, Inferno Rig,
HoloFoil SetCam): 6 passed. `Titles/Render`: 16 passed.
