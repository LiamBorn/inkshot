# wf-import: changes (2026-11-04)

## Studio (WIP, Edit mode; no playtest started, no suite run)

| When | What | Undo |
|---|---|---|
| 17:00 | Renamed `StarterGui.UI.Drafts.WeaponsScreen_Import` (the 10-15 InkShot Loadout import, Figma 938:147) → `WeaponsScreen_Import_Loadout1015`, attribute `ParkedNote` added (lead's request). Nothing deleted. | rename back (after moving the new draft away) |
| 17:01 | Created `StarterGui.UI.Drafts.WeaponsScreen_Import` (ScreenGui, Enabled false) from `build.lua` (inline; plan / asset / Scaler checksums verified in Studio). One ChangeHistory step "Import 1639:2455 FinalWeapons". | delete the ScreenGui |
| 17:02 | Post-build on it only: 35 UITextSizeConstraints removed (FitLine labels), Screen → `Final` (+ Version "Final"), Background → Final (Crop, ZIndex 0), Board ZIndex 1, SplatBR Crop, attrs Design / Note, DisplayOrder 0. One step "WeaponsScreen_Import post-build". | — |
| 17:03–17:20 | Checks only: unsaved, non-archivable probe / preview / load-check ScreenGuis (`ProbeWeaponsScreen_Import*`, `WeaponsScreen_ImportPreview`, `WeaponsScreen_ImportLoadCheck`, `WF_ImportLoadControl`), each destroyed in the same call or right after; temporary attributes `TmpPreload` / `TmpLoad` on the draft, cleared. | — |

Not touched: the live `StarterGui.UI.WeaponsScreen` (only read: its Scaler source, DisplayOrder, settings), every script,
the Shop / Inventory / Missions screens and modules.

The Scaler in the new draft is byte-identical to the live `WeaponsScreen.Scaler` (4,123 bytes, checksum 4277262801):
the swap needs no Scaler change.

## Figma (Splatoon UI 6bTQxv11dp3IMSu63qjgwm)

- 16:49 took `reference/admin_dashboard/build/.figma_lock`; created page "TEMP import sheet (delete me)" `1675:38`
  (sheet `1675:39`, stored plan `1675:120`); exported the sheet at 2x and the group's raw images.
- 16:55 deleted page `1675:38` by its id (checked: no TEMP page left), released the lock.
- The user's layers were only read (the hidden Buy / Message / TEST splat were exported from the planner's clones, not
  by showing them). The group's bounds were re-read after the export: unchanged (−7564, 13028, 1979 × 1080).

## Uploads

38 images (`uploads.json`, ASSETS.md), uploaded from `final/` on 127.0.0.1:8912 (server stopped at the end).
