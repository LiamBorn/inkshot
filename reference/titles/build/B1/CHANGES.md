# B1 render core — changes (2026-10-12)

Helper B1 (titles build). All scripts are new; nothing outside CONTRACT §1 "B1" was touched.
Local copies: `src/` (game code + TitlePreview), `specs/`. `install.lua` = the HTTP installer used from Studio (port 8862).
Checksum = (h*31 + byte) mod 2^32 of the live Source; "before" is "new" for every script.

| Script | Final checksum | Local copy |
|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.UI.Titles` (Folder) | — | — |
| `…Titles.TitleMath` | 674900912 | src/TitleMath.lua |
| `…Titles.TitlePainter` | 1980018061 | src/TitlePainter.lua |
| `…Titles.TitleShapes` (extra: engine.js shapes) | 1649137311 | src/TitleShapes.lua |
| `…Titles.TitleText` | 3682972233 | src/TitleText.lua |
| `…Titles.TitleRender` | 80174023 | src/TitleRender.lua |
| `…Titles.Looks` (Folder) | — | — |
| `…Titles.Looks.FrostGlint` | 374123750 | src/Looks/FrostGlint.lua |
| `…Titles.Looks.GoldVolt` | 1510587201 | src/Looks/GoldVolt.lua |
| `…Titles.Looks.FreshInk` | 3574598780 | src/Looks/FreshInk.lua |
| `ServerStorage.DevTools.TitlePreview` | 2334917405 | src/TitlePreview.lua |
| `ServerStorage.Tests.Titles.RenderMath.spec` | 1402162980 | specs/RenderMath.spec.lua |
| `ServerStorage.Tests.Titles.RenderPainter.spec` | 671876632 | specs/RenderPainter.spec.lua |
| `ServerStorage.Tests.Titles.Render.spec` | 2249152307 | specs/Render.spec.lua |

## What was built
- **TitleMath**: engine.js maths; `hash` is bit-exact (Math.imul / `>>>` through bit32, verified against node values).
- **TitlePainter**: immediate-mode pools (ImageLabel, solid Frame+UICorner, soft-dot fallback Frame+UIGradient,
  ring Frame+UIStroke, line Frame+UICorner (+lazy UIStroke rim), TextLabel+UIStroke), property writes only on
  change, End() hides leftovers, pools capped at 128, Push/Pop canvas transform, z → ZIndex = round(z*10).
  Positions are written as Scale of a 100 px root (sub-pixel motion).
- **TitleText**: GetTextBoundsAsync prefix layout (cached), layers glow×3 → shadow → split C/M → stroke-only →
  fill → shine; per-letter labels only while letters move (word labels at rest); horizontal per-letter gradients get
  each letter's share; SetSplit / SetSlices (clipped bands). Matches the canvas by two measured font corrections:
  TextSize = size × em factor (Roblox TextSize is the hhea line height) and a per-font baseline raise (canvas
  "middle" sits ~0.064 em higher); vertical gradients are mapped back onto the canvas em box.
- **TitleRender**: root frame, look loading with fallback, LOD (Lite = painter off, Off/t<0 hidden), Rig hooks,
  Bounds, Measure, Stats, Destroy.
- **Looks**: FrostGlint, GoldVolt, FreshInk (ports of tags.js, same seeds/timings). Compared at t = 5.4, size 78.4
  (the stills' 2.45x) with media/stills: name size/position within 1 px, gradients within 1-2 RGB, GoldVolt bolt and
  FreshInk drip land on the same pixels as the videos.
- **TitlePreview**: Show(ids, t | {times}, opts) / Clear(owner) — Owner-suffixed ScreenGui, fixed clock, row previews.

## Measurements
- Overhead (Size 32, 600 steps): FrostGlint 20 GuiObjects (0.06 ms/step), GoldVolt ≤ 67 (0.2 ms), FreshInk 16 (0.02 ms);
  GoldVolt with an 18-letter name: 67. Row (Size 22) GoldVolt 33.
- Specs `Titles/Render*`: 16 passed, 0 failed.
