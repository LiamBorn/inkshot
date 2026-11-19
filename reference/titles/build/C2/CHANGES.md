# C2 title looks — changes (2026-10-12)

Helper C2 (titles build, wave 2). Ported 7 title looks from `preview/src/tags.js` (Developer) and `tags2.js` (Set 2)
to Luau look modules, same seeds / timings / colours / sizes. Nothing outside my 7 modules + 1 spec was touched
(TitleRender / Painter / Text / Shapes / Math / Textures untouched). Local copies: `src/Looks/`, `specs/`.
`install.lua` (copy of B1's) created the modules from http://127.0.0.1:8865; `push.lua` updated them, guarded by
`checksums.json` (the live checksum each push expected). Checksum = (h*31 + byte) mod 2^32; "before" = new.

| Script | Final checksum | Local copy |
|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.UI.Titles.Looks.Developer` | 1291936925 | src/Looks/Developer.lua |
| `…Looks.NebulaDrift` | 2343017688 | src/Looks/NebulaDrift.lua |
| `…Looks.HighRoller` | 1733358321 | src/Looks/HighRoller.lua |
| `…Looks.RoyalFireworks` | 2168490528 | src/Looks/RoyalFireworks.lua |
| `…Looks.GoldRush` | 3649693728 | src/Looks/GoldRush.lua |
| `…Looks.FangCrest` | 4097838978 | src/Looks/FangCrest.lua |
| `…Looks.BloodMoon` | 3017144699 | src/Looks/BloodMoon.lua |
| `ServerStorage.Tests.Titles.Looks2.spec` | 3362280220 | specs/Looks2.spec.lua |

## Fonts (all exist in Studio's content/fonts/families)
Developer BuilderSans ExtraBold + BuilderMono Bold (badge); NebulaDrift Montserrat Heavy (= Black); HighRoller Oswald
Bold; RoyalFireworks Merriweather **Regular** (the preview used Merriweather-Regular and bolded it with the gradient
stroke + dark glow, as here); GoldRush TitilliumWeb Bold; FangCrest DenkOne; BloodMoon GrenzeGotisch Bold.

## Decisions / workarounds
- **Additive ("lighter") layers** → normal blending, tinted as "colour added onto the stills' grey-blue backdrop"
  (`lift`) plus one soft core glow behind the name where the puffs pile up. The Smoke art peaks at 0.42 opacity, so
  additive clouds run at alpha 1.
- **Text glow cap (render core):** Roblox caps a text UIStroke at ~0.14 × TextSize (measured: 14 px at TextSize 100,
  7 px at 50), so every TitleText glow wider than ~0.17–0.22 em is truncated (all looks, B1's too). HighRoller's
  0.3 em pink bloom is visible in its still, so it adds one rounded rect per letter behind the name (Oswald metrics
  measured at Size 78.4). Others (Nebula 0.24, RoyalFireworks 0.3 @ 0.12, FangCrest 0.24, Developer 0.22) left as is.
- **Look-owned instances** (the Painter has no gradients / clipping):
  - GoldRush band = one Frame + UICorner + UIGradient under the render root (made in Build, hidden at Lite).
  - Developer badge = 2 Frames (shadow, pill with UIStroke + UIGradient outline and a UIGradient fill whose band is
    the clipped shine) + 2 TextLabels; stays visible at Lite (it is part of the name plate).
  Both die with Root:Destroy().
- RoyalFireworks fireworks are a local port of engine.js `firework` (brighter / wider streaks: no alpha knob on
  Sh.firework); ribbons are cached once whole; firework + GoldRush streak hashes cached per render (perf).
- FangCrest crown: FlameWhite has a grey base, so an outer lick + a white core lick + a pale glow behind.
- BloodMoon: the Moon art turns at 0.08 rad/s (like the JS craters), which also turns the baked shading / rim: at
  t = 5.4 the rim sits ~25° clockwise of the still.

## Measurements (Size 32, Overhead, 600 steps after a warm sweep; best of 3 for time)
| Look | GuiObjects Liam / Jonathan / SleepyOfficial | Row (22) | ms/step |
|---|---|---|---|
| Developer (Standard ≤ 80) | 32 / 48 / 72 | 26 | 0.05 |
| NebulaDrift | 50 / 50 / 50 | 21 | 0.29 |
| HighRoller | 49 / 53 / 59 | 24 | 0.29 |
| RoyalFireworks | 77 / 77 / 77 | 37 | 0.19 |
| GoldRush | 32 / 32 / 32 | 19 | 0.10 |
| FangCrest | 38 / 38 / 38 | 19 | 0.11 |
| BloodMoon | 26 / 26 / 26 | 15 | 0.13 |

## Visual check
TitlePreview at Size 78.4 / t 5.4 vs media/stills (same pixels for name, stars, cards, ribbon, glints, firework,
wings, fangs, eye, moon, badge), entrance grid (t 0.05–1.65) vs title_<Id>.mp4 frames, and Row previews vs the
server-list rows. Specs: `Titles/Looks2` 4/4, `Titles/Render` 16/16.
