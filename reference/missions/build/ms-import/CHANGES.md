# ms-import CHANGES (Missions build: Figma import + template)

Times are EST, 2026-11-04. Studio: WIP (`b278d768-…` after the 17:36 app restart). Nothing live was edited: no script,
no live ScreenGui, no profile or remote. Only new Drafts were added.

## Figma (read only for the user's frame)
- 17:44–17:49: Figma lock taken; TEMP page `1691:38` "TEMP import sheet (delete me)" with the planner sheet (`1691:39`),
  the stored plan (`1691:170`) and a Kit frame (`1693:38`: 8 clones); exported at 2×; TEMP page deleted by id; lock
  released. FinalChallanges `1598:407` re-read after: same bounds (−10759, 11337, 1922 × 1105.92), 7 children.

## Uploads (Studio `upload_image` from a local http.server on 127.0.0.1:8966)
- 55 pictures: R1..R86 (38 owners; 88 planned) + 17 template pictures. Ids in `uploads.json` / `assets.json` / README §4.
- Some batches timed out under load and were re-sent (re-sends return the same id; a lost batch may have left an
  unreferenced copy on the account, harmless).

## Studio
- **`StarterGui.UI.Drafts.MissionsScreen_Import`** built (18:3x) from `build.lua` 42,275 bytes / 1381142162 (pasted
  in 2 pieces, `_G.msimport.p1` 21,202 / 1301165580 + `p2` 21,073 / 455215902, joined and checked before loadstring):
  `Frame=89, ImageButton=15, ImageLabel=88, TextLabel=63 | anchors not 0.5,0.5: 0`, no missing assets.
- `post_build_final.lua` (FitLine labels lose their UITextSizeConstraint; BaseColor + Pattern to the full Screen,
  Pattern Crop, Z 0 / 1 under the Board's 2; gui `Note`): its 18:4x call came back "Target is not reachable" under the
  Weapons spec load, but it had run: found applied after the restart (0 UITextSizeConstraints on 63 FitLine labels,
  BaseColor / Pattern on the Screen, Note set). Not re-run. The draft now counts Frame 91 (the 89 parts + Screen +
  Board), ImageButton 15, ImageLabel 88, TextLabel 63, the importer's `Scaler` LocalScript, UICorner 20, UIGradient 8,
  UIShadow 1, UIStroke 1, UIAspectRatioConstraint 1.
- 19:00–22:30 Studio on hold (lead): the Weapons build's swap + suite, then a full Studio restart (new studio_id
  `5ba61b59-c4fe-4c66-8797-77c63de7e1a1`; `_G` emptied). Drafts.MissionsScreen_Import survived the save.
- ~22:30–22:55 after the lead's "Studio go":
  - **Probe (11 sizes)** of the draft: `off=Menu` only, at every size (the designed 2 / 5 / 21 px spill of the reward
    panel past the board, D21); **no new overlaps** at any size; **max section error vs Figma 0.00 px** at 1080p;
    63 texts, **none squeezed**.
  - **Inner check** (the plan table re-pasted as `_G.msimport.planSrc`, 19,541 bytes / 953572968, checked): **255 of
    255 parts found, 255 boxes, worst 2.00 px = only `Pattern`** (the post-build made it exactly the screen, 1920 × 1080,
    vs the plan's 1922 × 1082); every Board part ≤ 0.5 px; no ImageLabel without a picture.
  - **Visual compare** (Studio draws nothing in the background): `dump_layout.lua` → compacted JSON (31 KB) →
    `check/dump_draft.json` → `render_dump.py draft`: no picture missing; mean |diff| vs Figma's render **6.19 / 255**
    whole board (left column 8.5, sub tabs 10.8, cards 7.3, currency 15.2: text anti-aliasing + the glows' edges);
    `check/compare_draft.jpg` (Figma above, Studio's layout below): a match.
  - **`Drafts.PassScreen_Missions` BUILT** from `template.lua` (pasted as `_G.msimport.tpl1` 13,898 / 1597873887 +
    `tpl2` 13,527 / 915627859, joined 27,425 / **1874419092** = the file): `Frame=33, ImageButton=8, ImageLabel=58,
    ScrollingFrame=2, TextLabel=21` (122 nodes) + Minimal (a copy of `UI.PassScreen.Minimal`, 76 descendants);
    anchors not 0.5 outside Minimal: 0. Built unparented, placed by ONE parent write inside one ChangeHistory recording
    (no yields inside it, so no other session's edits can fall into the undo step; ~260 instances).
  - **`template_check.lua`**: 1080p **119 nodes, worst 0.01 px**, none over 0.5 px, none missing, 0 anchors off, no
    blank pictures, 14 texts none squeezed; at the 11 sizes (Fit.Scale = min(W / 1920, H / 1080)) **board error 0.00
    px, parts worst ≤ 0.02 px, Background = the whole screen** every time.
  - Spot checks: PortraitRing stroke `Inner`, FocusRing stroke `Outer` (the pcall'd property took), `Fit` 1,
    AspectRatio 1.777778, `FullGlow` UIShadow on the Fill, gui Enabled false / IgnoreGuiInset / ScreenInsets None /
    ResetOnSpawn false / Sibling / DisplayOrder 0, attributes Version / DesignWidth / DesignHeight / Figma / BuiltBy /
    Note, ring at 180 / 341.05 (18/19). Live `UI.PassScreen` untouched (Version QuestsPass, 3 children).
  - Tree sent to ms-screen, ms-ink and the lead. `_G.msimport` keeps `planSrc`, `tpl1`, `tpl2` (for a rebuild in this
    Studio session); the dumps were cleared. The local http.server on 8966 (this folder) was stopped.

## Local checks
- `redraw_template.py`: the template redrawn from its own node list + pictures, populated with FinalChallanges' rows,
  vs Figma's render of the board: no missing pictures; whole-board mean |diff| 6.9 / 255 (text anti-aliasing, the
  pattern under the soft edges); `check/template_compare.jpg`. Glow fit: the DAILY CHALLENGES tag's glow ring vs Figma
  1.77 → 0.58 mean error with the glow (0.30–0.40 alpha band).
