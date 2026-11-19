# FinalSettings import: changes (2026-11-02)

The import session's record, following CONTRACT.md §1.
- No existing script was edited and no playtest was started.
- No memory files were written.
- The live screens are untouched: `UI.SettingsScreen` is still `Design = "InkShot"`.

## Studio (WIP, Edit mode)

| What | Change | Checksum `(h*31+byte) mod 2^32` |
|---|---|---|
| `StarterGui.UI.Drafts.SettingsScreen_Final` | **new** ScreenGui (Enabled false), built by `build.lua` (30,237 bytes) | build.lua 3066397373 |
| `…SettingsScreen_Final.Scaler` | **new** LocalScript: the importer's standard Scaler, 4,123 bytes | 4277262801 |
| post-build (`post_build_final.lua`) | removed 28 `UITextSizeConstraint`s from FitLine labels; moved `Background` from Board to Screen (Crop, ZIndex 0); set attributes `Design = "Final"`, `Note`; `DisplayOrder` = the live SettingsScreen's (0) | n/a (instance edits only) |
| an earlier build of the same draft | built once, renamed `SettingsScreen_Final_old` and destroyed after the rebuild. The rebuild fixed `ToggleRow.OffLabel`, which sat 83 px above its row. | n/a |
| 18 images | uploaded through `upload_image` (ids in README §4 / `uploads.json`) | n/a |
| `Rail.Tab*.{Glow, Inactive, Active, Arrow}` | later, at fs-screen's request: a Rect attribute `Box` = `Rect.new(x, y, x + w, y + h)` in tab px, read from each part's own geometry (README §3) | n/a (attributes only) |

No `.lua` script in the place was read for editing or changed. The only script involved is the new `Scaler` inside the new draft.

**Rollback:** destroy `StarterGui.UI.Drafts.SettingsScreen_Final`. Nothing references it yet.

## Figma (`6bTQxv11dp3IMSu63qjgwm`, page InkShot)

| What | Change |
|---|---|
| `1549:38` "FinalSettings · Build" | **new** frame at (8188, 8844), right of FinalSettings Account |
| the user's pages `1467:618`, `1508:44`, `1508:229`, `1508:522`, `1508:941` | read only (cloned from); bounds re-checked after the import, unchanged |
| "TEMP import sheet (delete me)" `1554:38` | created by the planner, deleted at the end. Another session's TEMP page, `1555:38`, is still there; it was left alone. |

**Rollback:** delete frame `1549:38`.

## Local files

Everything is in `reference/final_settings/build/import/` (see README §7). The local server on port 8951 was stopped after the checks.
