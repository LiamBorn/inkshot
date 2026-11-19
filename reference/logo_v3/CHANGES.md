# New INKSHOT logo (2026-11-06)

The user sent a new INKSHOT logo (`source/inkshot_logo_v3_original.webp`, 2000 × 719 on a light watercolour
background) and asked for it to replace the old logo everywhere, with a transparent background.

## Where the old logo was
These were found with a scan of StarterGui, ReplicatedFirst, ReplicatedStorage, ServerStorage, StarterPlayer, Lighting,
ServerScriptService and Workspace, by asset id, by name and by text. Today's asset audit
(`../live_audit_2026-11-06/asset_ids.json`) agrees: the old ids are used only in ReplicatedFirst.

| Place | What it showed | Now |
|---|---|---|
| `ReplicatedFirst.LoadingGuiV2` (**live** join loading screen, Style V2) | old INK / SHOT halves + shine masks | new halves (every droplet kept) + masks; O / reticle / tap button moved to the new crosshair |
| `ReplicatedFirst.LoadingGui` (V1 look, the `Style = "V1"` rollback) | old halves, masks, flash, glow, 9-droplet sheet | new halves without the 9 sheet droplets, masks, glow, droplet sheet; O, OFlash, reticle, ink-shot start, zoom pivot |
| `ReplicatedStorage.Showroom.Room.BackWall.Logo` (weapon showroom wall, live) | the word "INKWAVE" standing in for a logo | the new full logo (`Art` ImageLabel); the INKWAVE TextLabel is kept, hidden |

Left alone:
- `UIController.Menus.Screens.Home` ("INKWAVE" title) is the old main menu. It is off in the live game
  (`Menus` settings-only mode while `RotationConfig.Enabled`).
- "Tune how InkShot looks…" (Settings) and "INSPIRED BY INKWAVE" (Credits) are text, not logos.
- `InkShot.png` (85346167817274) is the ink-shot projectile picture, not the logo.

## Background cut (`tools/cut_background.py`)
1. **Background plate.** The light, low-saturation pixels, blurred with a normalised convolution and filled under the
   logo.
2. **Flood fill from the border.** It spreads over pixels within 50 of the plate, and over pixels brighter than the
   plate. Everything it doesn't reach is opaque logo, so the white highlights and pale letter faces inside the dark
   outlines stay.
   - The threshold sweep (`check/sweep_*.png`) tried 20, 35, 50 and 65:
     - 35 kept the lavender haze and pale splash rims as white blobs on a dark screen.
     - 65 holed a droplet's highlight.
   - The thin white rim outside the dark outline (parts of the T and the base) goes with the background, so no broken
     slivers are left.
3. **Soft edges.** In a 3 + 2 px band, alpha is the projection of (C − plate) onto (nearest solid colour − plate). The
   edge colours are then un-mixed from the background, so no white fringe shows on the dark loading screen.

The output is `art/inkshot_logo_v3.png` (1853 × 599, transparent, cropped with an 8 px pad). The full-canvas copy is
`art/inkshot_logo_v3_transparent_full.png`. Previews: `art/check_dark.jpg`, `check_checker.jpg`, `check_light.jpg`.

## Slicing (`tools/slice_logo_v3.py`, as `loading_screen/tools/slice_logo.py` did for the old logo)
- **INK / SHOT split.**
  - Left of crop x 776 is INK and right of 916 is SHOT.
  - In between, light areas are decided as whole connected pieces, by side plus hue votes, so the seam has no
    zig-zag. The dark outline goes to the nearest half.
  - 2 px overlap.
- **Add-back check.** The halves, plus the droplets for V1, rebuild the logo exactly (max diff 0).
- **V2 halves** keep all 34 loose droplets. V2 shows no droplet pictures of its own.
- **V1 halves** leave out the 9 biggest droplets. Those droplets go on `V1_Drops.png` (488 × 62) and fly in from the
  seam as before.
- **Fit.** The art sits in the screens' existing 960 × 384 design-px logo box, 1040 px wide and centred.
  - V2's code places drops and the lock-on ring in those units.
  - At that size the O's white ring (125 src px; the old O's was ~140 of 1983) lands at 70 design px. That is exactly
    the radius V2's crosshair easter egg locks onto, so no code changed.
- **Measured points.**
  - O centre: source (1462, 406), logo box (0.75812, 0.55335).
  - Baseline / V1 zoom pivot: 0.81497.
  - `tools/make_swap.py` computes every value from `art/v3/layout.json`.

## Assets (`art/v3/assets.json`; uploaded as LiamBorn via upload_image; ContentProvider Success in Edit)
| Piece | Id |
|---|---|
| V2 Ink / mask | 72554706283677 / 139487727814238 |
| V2 Shot / mask | 102791077071780 / 128107144112243 |
| V1 Ink / mask | 100609188615992 / 86256419794119 |
| V1 Shot / mask | 104970450531086 / 117643588884077 |
| V1 glow | 111478139989038 |
| V1 droplet sheet | 111371832622839 |
| Whole logo, 1024 × 331 (showroom wall; reusable) | 99330039524543 |

## Spec change
`ServerStorage.Tests.Loading.LoadingAssets.spec` pinned the old art's numbers. Three constants were updated by exact
replacement with a checksum guard (old 331361054, new 2583796447; the original is in `code/orig/`):
- the droplet sheet: 432 × 70 → 488 × 62;
- Pivot: 0.82 → 0.81497 (± 1e-4);
- OCentre X: 1501 / 1983 → 0.75812, plus a new Y check, 0.55335.

## Verification
- **Old ids.** The rescan found 0 old-logo ids anywhere outside the backup folder (33,101 instances).
- **Specs.**
  - `Loading`: 128 passed, 0 failed. Before the spec update, 2 failed on the pinned old numbers.
  - `Showroom`: 73 passed, 0 failed.
- **Edit-mode renders of the real module and templates.**
  - `check/studio_v2_idle.jpg` (live V2).
  - `check/studio_v2_shot_lockon.jpg`: the lock-on reticle sits on the new O.
  - `check/studio_v1_idle.jpg` (V1 look, droplets in place).
  - `check/studio_showroom_wall.jpg`.
- **Studio playtest (play client).**
  - The join loaded normally.
  - A DevBridge `Replay` (Full) showed the new logo: `check/play_client_loading_v2.jpg`, Ink.Art loaded.
  - `check/play_client_probe.jpg`: the new pictures load in 0.4 s on the client.
  - `ContentProvider:PreloadAsync` with string ids reports Failure on the Studio play client for old and new ids
    alike. Don't use it as a probe there; an ImageLabel's `IsLoaded` is the real check.

## Rollback
Run `code/rollback.lua` in Edit. It puts back the three Logo frames from `ServerStorage.LogoBackup_2026_11_06`, which
`swap.lua` saved before changing anything. Then restore the spec from
`code/orig/LoadingAssets.spec.331361054.lua`.

## Not done here
- The Studio edits still need **File → Publish** to reach live servers. Save the place as well.
- The experience **icon and thumbnails** on the Roblox page are set on the Creator Dashboard, not in the place. Use
  `art/inkshot_logo_v3.png` there.
- Figma mock-ups that still show the old logo were not touched.
- InkSync / Rojo risk: a sync that rewrites ReplicatedFirst or the Tests folder from files would undo this. The local
  copies are here.
