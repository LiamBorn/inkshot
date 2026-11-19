# C3 looks: changes (2026-10-12)

Helper C3 (titles build, wave 2) ported 7 Set 2 looks from `preview/src/tags2.js`: Eclipse, Hexfire, VoidShards,
AcidSplat, SwampGas, StormVortex and ShadowAura. All of them are SizeClass "Showcase". Only my 7 look modules and my
spec were created. The B1 core (TitleRender / Painter / Text / Shapes / Math) and TitleTextures are untouched; their
checksums still equal B1's and the coordinator's.

Local copies:
- `src/Looks/*.lua`
- `specs/Looks3.spec.lua`
- `install.lua` (B1's HTTP installer, served on port 8866)

Checksum = (h*31 + byte) mod 2^32 of the live Source. "Before" is "new" for every script.

| Script | Final checksum |
|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.UI.Titles.Looks.Eclipse` | 4280359168 |
| `…Looks.Hexfire` | 908985929 |
| `…Looks.VoidShards` | 1659577403 |
| `…Looks.AcidSplat` | 690210039 |
| `…Looks.SwampGas` | 3473262614 |
| `…Looks.StormVortex` | 3496454167 |
| `…Looks.ShadowAura` (+ Rig) | 1834903652 |
| `ServerStorage.Tests.Titles.Looks3.spec` | 2611580993 |

## Fonts

All the families exist (checked with `GetFamilyInfoAsync` and `GetTextBoundsAsync`):

| Look | Font |
|---|---|
| Eclipse | Arimo Bold |
| Hexfire | PermanentMarker |
| VoidShards | Zekton, TextScale 1.12, stroke in its own fill gradient plus a dark glow copy |
| AcidSplat | FredokaOne |
| SwampGas | BuilderSans Bold, TextScale 1.04 |
| StormVortex | Roboto Bold |
| ShadowAura | BuilderSans ExtraBold |

## Port notes

- **Same maths as the preview.** Every look uses the same hash seeds, timings, sizes and colours as tags2.js.
  - The preview measures `W` at `S.size`, so VoidShards and SwampGas use `N.Width / TextScale`.
  - Per-render constants (puff options, shard and arc orbits) are built once in Build and kept in `ctx.State`.
- **"lighter" (additive) layers.** These are drawn with normal blending in paler or stronger tints, matched by sampling
  the pixels of the stills:
  - Eclipse corona: two Corona copies, an orange halo (0.92 r) under a near-white ring (0.8 r). The flare alpha is 1.8x.
  - Hexfire: each flame body is drawn twice (mint), with a white core copy inside.
  - SwampGas: the mist is pale green at alpha 0.75.
  - StormVortex: the glow rim is paler, wider and stronger, and each arc head gets a white core dot.
  - ShadowAura: the flames are pale violet.
- **Glows.** engine.js stroked the glow one letter at a time, so neighbouring letters overlapped (about 1.5x). One word
  label doesn't, so the coloured glow alphas are 1.5x the preview's (Hexfire, VoidShards, SwampGas, StormVortex,
  ShadowAura).
- **StormVortex arcs.**
  - The arcs are painter Lines, decimated from 22 segments to 10 (8 in a row).
  - Each segment is one Frame. Its UIStroke rim is the 3x-wide glow, so there is one object per segment, not two.
  - The crackle uses `Sh.strokePath` with decimation and an edge rim.
- **VoidShards shards.** Front shards get a white copy of the art at 1.14x behind them: this is the preview's white
  shard stroke, which the tinted art loses.
- **AcidSplat goo.**
  - The goo is SplatHoles art (holes plus rim shading), turned at most ±0.6 rad so its shading stays on top.
  - Each blob gets a soft yellow highlight, kept small enough to stay on the goo.
  - The preview erased its 6 holes through the whole goo canvas, which UI can't do. Here the holes are the art's own.
- **ShadowAura Rig** (Overhead, Full LOD only):
  - 3 Beams, all with LightEmission 1, Brightness 3, FaceCamera, and SoftLine wrapped and scrolling (TextureLength 2.5,
    speed 0.6-0.8).
  - Two side beams splay out from the name (0.5 → 1.2 studs wide, #a03cff). One middle beam (0.35 → 0.9, #7a2ad8).
  - Top attachments are on HeadTop's part, bottom attachments on Root. If there is no Root, both go on the head part.
    Every instance is non-Archivable.
  - Draw (≤ 30 Hz) does four things:
    - it spreads the beams across the viewer's screen and 0.8-1 stud toward the viewer;
    - it starts them just under the name, which it reads from the BillboardGui ancestor and the camera, because the
      overhead billboard is pixel-sized;
    - it fades them in 0.6 s after equip (Transparency is rewritten only while the fade changes);
    - it shimmers their width.
  - The cleanup destroys every instance the rig made and clears `State.aura`.
  - Verified in Edit mode on a dummy in a non-Archivable Workspace folder, which was removed afterwards.

## Budget

Showcase, Size 32, Full LOD, Overhead. Time per step is the minimum over 10 runs of 60 steps, interleaved with GoldVolt
because Studio was shared and noisy. B1 measured GoldVolt at 0.2 ms.

| Look | ms / step | vs GoldVolt | GuiObjects "Liam" | 17-char name | Row (27) |
|---|---|---|---|---|---|
| GoldVolt (B1, reference) | 0.192 | 1.00 | 66 | 67 | 36 |
| Eclipse | 0.068 | 0.35 | 19 | 19 | 15 |
| Hexfire | 0.161 | 0.84 | 78 | 78 | 15 |
| VoidShards | 0.179 | 0.94 | 48 | 48 | 23 |
| AcidSplat | 0.066 | 0.35 | 53 | 53 | 18 |
| SwampGas | 0.111 | 0.58 | 27 | 27 | 16 |
| StormVortex | 0.230 | 1.20 | 76 | 76 | 27 |
| ShadowAura (UI part) | 0.128 | 0.67 | 44 | 44 | 21 |

The ShadowAura rig adds 3 Beams and 6 Attachments, with about 12 property writes per step.

## Specs

`Titles/Looks3` has 9 tests and passes 9/0:
- it loads the 7 looks;
- for each look, it builds on a Preview surface and steps 300 times over 0-10 s with no Draw error and ≤ 110
  GuiObjects; a replayed sweep makes nothing new; the Row surface builds; Destroy cleans up;
- it checks the ShadowAura rig on fake HeadTop / Root parts in a non-Archivable, unparented folder: 3 beams appear at
  Full; Lite and Destroy remove them; a Row never builds them; the bare Rig cleanup removes everything; no HeadTop
  means no rig.

`Titles/Render` passes 16/0.

## Visual check

Each look was compared at t = 5.4 and size 78.4 at (620, 430) against `media/stills/tag_<Id>.png`, then again as an
entrance strip (0.05-2.4 s) with the TAB rows. The `TitlesPreview_C3` previews were cleared after each capture.

## Open / for other owners

- **Art (coordinator).** The satellite drops in Splat1-3 and SplatHoles are cut off at the texture edges. For example,
  SplatHoles' alpha bounding box runs x 0-256. These show as "D"-shaped crumbs around AcidSplat. The fix is to redraw
  the art with a margin.
- **B1, optional.** Per-letter glow accumulation could be a TitleText-wide factor rather than per-look alphas.
- **B1, optional.** A public `Render.Errored` would be nicer. The spec reads the private `_errored`.
- **B2.** ShadowAura reads the overhead billboard's `Size` / `SizeOffset` / `StudsOffsetWorldSpace` to find the name. A
  studs-sized billboard (`Size.Y.Scale`) is handled too.
