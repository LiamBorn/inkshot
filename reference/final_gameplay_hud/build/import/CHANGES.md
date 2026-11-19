# import piece — CHANGES (2026-10-21)

**What:** Figma FinalGameplayHUD `1059:1884` + page overlays `1189:497`, `1189:519`, `1213:823` imported into the WIP place as
`StarterGui.UI.Drafts.FinalGameplayHUDScreen_Import` (`Enabled = false`), plus the template art the lead needs.

**Scripts touched:** none. Nothing outside `StarterGui.UI.Drafts` was created or changed, except the skill's own Scaler
LocalScript inside the new draft (written by the builder). No playtest was started; no spec was run.

**Instances:** one new ScreenGui `Drafts.FinalGameplayHUDScreen_Import` (CanvasGroup 2, Frame 77, ImageLabel 94, TextLabel 77),
built from `reference/final_gameplay_hud_figma_export/build.lua` (39797 bytes, checksum `(h*31+byte) % 2^32` = 2797986084)
inside one ChangeHistory recording. Post-build edits on that draft only: 77 FitLine UITextSizeConstraints removed (skill
post_build) and the 8 kill-feed name labels set to Nunito ExtraBold as drawn. Temporary, non-archivable probe / dump copies
were made in StarterGui (and once in CoreGui for a capture attempt) and destroyed in the same calls.

**Uploads:** 70 import pictures (`../../../final_gameplay_hud_figma_export/uploads.json`) and 31 template-art pictures
(`art/uploads.json`); every id is in `assets.json`. All 70 + 36 (art + reused icons) ids load (`AssetFetchStatus.Success`).
Several upload batches timed out or lost their connection after Studio had fetched their pictures (about 20 of them across
R1-R60 and two art pairs); those pictures were uploaded again, so some unused duplicate assets may exist in the group.

**Figma:** only the skill's TEMP page (`1232:2`, with the sheet, the stored plan and the art frames) was created; it is deleted
and the design was re-read afterwards (unchanged).

**Files here:** `assets.json` (from `make_assets.py`), `art/` (exports, `art_pieces.json`, `make_art.py`, `verify_art.py`,
`final/` pictures, `out.json`, `check/` proofs), this file. The import's own records: `reference/final_gameplay_hud_figma_export/`
(README.md, params, plans, sheet, final/, checks, compare.jpg).

**Live checks owed (lead):** the 9-slice SliceScale rule under the template's own scaling (UIScale vs AbsoluteSize), and the
InkTint pictures painted with the live match palette.
