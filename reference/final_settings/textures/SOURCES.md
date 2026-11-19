# Settings textures: sources

Picked 2026-11-02 from https://ui-resources.com/ (a free, community-run UI resource library), at the user's request ("Use this website to access the textures").
The site states no licence: its Terms of Service link returns 404. Only the two halftones are in use; credit amz and Akie wherever the game's credits end up (the Credits row went with the Account page on 2 Nov; its new home was left for later on 3 Nov), and check with them before a paid release if needed.

| Prepared file | Source resource (ui-resources.com) | Creator | Original file | Changes |
|---|---|---|---|---|
| `prepared/tex_stripes.png` (64 × 64), **not used since 2026-11-02 (removed at the user's request)** | "Lines" (id 102955468) | not listed | `ui-resources/lines_img2310.png`, 1280 × 1280, one stripe period | Scaled to 64 × 64 (still one period, so it tiles with no seam); luminance turned into alpha, white on clear |
| `prepared/tex_grunge.png` (540 × 960), **not used since 2026-11-02 (removed at the user's request)** | "Scratch texture" (id 146164592) | not listed ("provided") | `ui-resources/scratch.png` | Luminance × 1.6 turned into alpha, white on clear |
| `prepared/tex_halftone_fine.png` (745 × 791) | "Corner Halftone effect" (id 1201) | Akie | `ui-resources/corner_halftone_akie.png` | Cropped to the dots |
| `prepared/tex_halftone_bold.png` (289 × 292) | "Halftone" (id 14) | amz | `ui-resources/corner_halftone_amz.png` | Turned 180° (dense corner top-right) and cropped to the dots |

The other files in `ui-resources/` are candidates that were compared and not used: dots, slashes, grids, dirt, checkerboard and more halftones.
`tools/tex_prep.swift` does every change listed above.
