# inv-import CHANGES (WIP place 116196356143708), 2026-11-04

Session inv-import of the FinalInventory build (`../CONTRACT.md`). No script in the place was created or edited (the
staged ModuleScripts below were builders, destroyed after their run); the live `StarterGui.UI.InventoryScreen` and every
spec are untouched.

| Time (UTC) | Change | Before → after |
|---|---|---|
| 22:07 (17:07 EST) | Figma: TEMP page "TEMP import sheet (delete me)" `1680:38` created by the planner (sheet `1680:39`, plan store `1680:187`), exported, deleted by its id; `.figma_lock` held 17:02–17:07 EST | none → none (the user's layers untouched; group bounds unchanged) |
| 22:49–22:54 | `.push_lock` held | |
| 22:50 | `ServerStorage.InvStage.Import_Build` staged (build.lua, 36,619 bytes, checksum 2325465779), verified in Studio, run, destroyed | — |
| 22:50 | **created** `StarterGui.UI.Drafts.InventoryScreen_FinalImport` (Frame 28, ImageButton 19, ImageLabel 86, TextLabel 49) | absent → built |
| 22:51 | post-build on the import (inline): 48 FitLine UITextSizeConstraints removed, Background moved Board → Screen (Crop, ZIndex 0), 18 splats ScaleType Crop, gui attribute Note | |
| 22:52 | `ServerStorage.InvStage.Import_Template` staged (template.lua v1, 23,583 bytes, checksum 2026709146), verified, run, destroyed | — |
| 22:53 | **created** `StarterGui.UI.Drafts.InventoryScreen_Final` (Frame 38, ImageButton 10, ImageLabel 46, ScrollingFrame 1, TextLabel 37, UIAspectRatioConstraint 2, UICorner 17, UIGradient 1, UIScale 11, UIStroke 2) | absent → built |
| HANDED TO THE LEAD (Studio link down 00:08Z, Mac out of memory) | `Drafts.InventoryScreen_Final.Final.Board.Grid.CanvasSize`: `{1,0},{1,0}` → `{0.8021,0},{0.7593,0}` (= 1540 / 1920, 820 / 1080: CanvasSize Scale is relative to the ScrollingFrame's parent, inv-binder's probe); template.lua v2 = 23,601 bytes, checksum 3848821284 | |

Uploads (Roblox assets, not place changes): 33 import pictures (`../../../final_inventory_figma_export/uploads.json`)
and 9 template pictures (`art/uploads.json`).

Temporary, non-Archivable probe ScreenGuis (`ProbeInventoryScreen_*`) were created in StarterGui for the checks and
destroyed in the same task. Check results were kept in attributes on the two drafts (`ProbeResult`, `LoadCheck`,
`InnerDump`): clearing them was handed to the lead with the canvas fix and the rest of the image-load check (README §4).

## Rollback

Both drafts are new and nothing references them: delete `StarterGui.UI.Drafts.InventoryScreen_FinalImport` and / or
`StarterGui.UI.Drafts.InventoryScreen_Final` to undo. (The lead moves `Final` into `UI.InventoryScreen` at the swap;
after that, `Look = nil` is the rollback, CONTRACT §6.)
