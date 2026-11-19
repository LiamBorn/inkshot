# shop2-import — CHANGES (2026-11-11 / 12)

Session **shop2-import** of the Shop v2 build (CONTRACT `../CONTRACT.md` §1 row "Shop v2 build: import + page template",
§3 the template, §4.4 ShopLayout). Everything in Studio is in WIP Edit mode: `StarterGui.UI.Drafts` (nothing live
changed) and `LC.Screens.ShopPage.ShopLayout` + `ServerStorage.Tests.Shop.ShopPageLayout.spec`.

STATUS (2026-11-12 04:29Z): DONE. Both drafts built and checked; ShopLayout v2 pushed (with fix 1); its spec
pushed with fix 2 and green alone (17 / 17) and with shop2-page's spec (Shop/ShopPage 44 / 44); staging removed;
nothing live changed (the lead swaps next). Details in §3.

## 1. Figma (Splatoon UI `6bTQxv11dp3IMSu63qjgwm`, InkShot `863:146`, FinalShop `1598:738`)

- Read-only dumps of the frame (10 children; Store Menu `1598:981` with Featured / Daily Deals / Crates & Boosts / Gem
  Packs / Coin Packs; the Picks · States `2037:160` with Gem Confirm `2037:83`, Gift Picker `2037:135`, the two toasts
  `2037:143` / `2037:156`, Not Enough Gems `2037:159`; the Scroll Bar `2037:163`).
- `.figma_lock` taken 22:24:34Z. TEMP page **`2044:38`** "TEMP import sheet (delete me)": the planner's sheet `2044:39`
  (1846 x 5508), plan store `2044:406` (44,268 chars, hash 972566880 — local copy `plan_raw.lua` MATCH), export bands
  `2046:38/39/40`, Kit1 `2046:41` (the 20 rarity pictures), Kit2 `2046:42` (Featured base / panel / panel silhouette,
  the LEGENDARY card tag, the card and Featured selected faces). **Deleted by its id ~22:45Z** (after switching to
  InkShot); FinalShop's bounds re-read unchanged (-8672, 11310, 1920 x 2160, 10 children); lock released. The user's
  frame was not edited (clones only).
- New planner feature (local copy `planner_dd.js` = the skill's planner.js + `make_planner_dd.py`): **dedupe** —
  identical pictures share one sheet slot and key (shapes / paints / effects / transforms compared; colours ignored for
  tinted pictures): 255 pictures -> 90 on the sheet. Worth folding into the skill (follow-up).
- Rarities (CONTRACT §3 Templates.Rarities): every rarity from ONE source card each (Lotus `1639:2324` small, 15,000
  Gems `2020:239` wide) with Figma's own variant toggled in RaritiesBackground / RaritiesMain and the corner accent set
  to that rarity's Figma colours (Epic E1A9F2/E2B1F1, Rare A9D4F2/B1D7F1, Uncommon A9F2AE/B1F1B5, Legendary from the coin
  card F2D4A9/F1D6B1). **Common has no card in the frame**: its accent #EEEEEE/#EEEEEE is derived from the other four
  (band = 169 + 0.299 x (main - 1), triangle = 177 + 0.262 x (main - 1), exact for those four). Plates are coloured
  pictures (the binder copies Image only).
- **LEGENDARY card tag**: not in the frame; built from the BEST VALUE tag's shape (119 x 31 + its shadow) in the
  Featured LEGENDARY tag's colour #FFC12A, white label (as the Featured RarityTag).

## 2. Pictures (81 uploads + 23 reused)

Export: 2x bands of the sheet stitched to `sheet.png` (3692 x 11016), Kit1 3652 x 3956, Kit2 3822 x 3630; raw source
images under `raw/` (21, by SHA-1). `prepare.py` (no_merge R27 / R32 / R57 / R63: textures that differ only in the
corner-accent colour) -> 84 raw-import pictures; then `post_prepare.py`: splats -> the shared white splat K_SPLAT
(tinted, at the Figma mask rects), price faces -> white-bodied faces (K_FACEF reused, K_FACEC2 new; tinted #FFC25A),
the pattern -> 11-05's R1 (Figma render 0.03 / 255 apart). 19 more pictures equal 11-05 uploads (< 0.2 / 255): reused.
Uploads from `http://127.0.0.1:8966` in batches of 5 (two timed out under load: re-sent in 2-3s; ids of a timed-out
batch are lost, the assets may exist twice).

Reused (new key -> 11-05 key / asset id):

| key | 11-05 | asset id |
|---|---|---|
| R4 | 11-05 R5 | 138792083254063 |
| R5 | 11-05 R6 | 117373718108740 |
| R6 | 11-05 R7 | 136366662359174 |
| R7 | 11-05 R8 | 84243658160584 |
| R8 | 11-05 R9 | 83477828329131 |
| R9 | 11-05 R10 | 93848657319439 |
| R10 | 11-05 R11 | 125839059327353 |
| R11 | 11-05 R23 | 118308422909717 |
| R12 | 11-05 R24 | 126293918030671 |
| R24 | 11-05 R32 | 91023804818279 |
| R34 | 11-05 R49 | 110045079065238 |
| R42 | 11-05 R67 | 139118891088321 |
| R44 | 11-05 R76 | 79736123031045 |
| R65 | 11-05 R12 | 114753223430204 |
| R68 | 11-05 R15 | 70690908074171 |
| R69 | 11-05 R16 | 81165907497610 |
| R70 | 11-05 R17 | 95532265097832 |
| R72 | 11-05 R20 | 72694186017701 |
| R76 | 11-05 R22 | 83519199078420 |
| K_PAT | 11-05 R1 | 78746194294985 |
| K_SPLAT | 11-05 K_SPLAT | 97457283276672 |
| K_FACEF | 11-05 K_FACEF | 117600527831101 |
| K_SELF | 11-05 K_SELF | 82097408062218 |

Uploaded (key | asset id | px | part):

| key | asset id | px | part |
|---|---|---|---|
| R13 | 102737867769706 | 530 x 702 | Card1/Main |
| R16 | 80327770608422 | 528 x 658 | Card4/Texture |
| R15 | 117982631455713 | 506 x 678 | Card1/Texture |
| R14 | 84108498773740 | 506 x 678 | Card1/Shade |
| R17 | 130873340213183 | 459 x 170 | Card1/Item |
| R25 | 101997899380878 | 530 x 702 | Card4/Main |
| R23 | 71154334370402 | 66 x 64 | GiftBtn/Icon |
| R20 | 128273839978034 | 332 x 108 | SelectedBuy/BuyTexture |
| R27 | 86037961341681 | 506 x 678 | Card4/Texture |
| R22 | 108858788792541 | 132 x 132 | GiftBtn/Face |
| R28 | 132941475030954 | 435 x 262 | Card2/Item |
| R35 | 79018485690502 | 296 x 290 | Card1/Item |
| R31 | 134104110312975 | 530 x 702 | Card1/Main |
| R33 | 74660364714171 | 313 x 281 | Card3/Item |
| R32 | 78605382356091 | 506 x 678 | Card1/Texture |
| R43 | 123975603345765 | 296 x 290 | Card3/Item |
| R38 | 131129117825558 | 506 x 680 | Card2/Shade |
| R40 | 83817893162394 | 506 x 678 | Card2/Texture |
| R36 | 117370120261388 | 68 x 68 | SelectedBuy/GemIcon |
| R41 | 115322042204599 | 296 x 290 | Card2/Item |
| R47 | 82055944257541 | 438 x 366 | Item/Art |
| R48 | 120500633016658 | 466 x 364 | Item/Art |
| R50 | 115150312713656 | 1024 x 642 | Card5/Plate |
| R46 | 85712836713932 | 268 x 268 | Item/Art |
| R49 | 121441538207359 | 502 x 362 | Item/Art |
| R53 | 125342563845221 | 1024 x 635 | Card5/Texture |
| R52 | 92760634631172 | 1024 x 635 | Card5/Shade |
| R54 | 91755221727809 | 1024 x 604 | Card5/Texture |
| R51 | 103357360566947 | 1024 x 643 | Card5/Main |
| R55 | 79117113486220 | 672 x 452 | Item/Art |
| R59 | 111767136511381 | 438 x 366 | Item/Art |
| R57 | 116744041570775 | 506 x 678 | Card4/Texture |
| R56 | 87759273059582 | 530 x 702 | Card4/Main |
| R58 | 109718881380457 | 268 x 268 | Item/Art |
| R60 | 78887608863398 | 466 x 364 | Item/Art |
| R61 | 85624223826013 | 502 x 362 | Item/Art |
| R62 | 86804750920159 | 1024 x 643 | Card5/Main |
| R63 | 77908250675602 | 1024 x 635 | Card5/Texture |
| R64 | 103178251745623 | 672 x 452 | Item/Art |
| R66 | 92565659280952 | 1024 x 957 | Featured/Art |
| R75 | 73930698752321 | 86 x 84 | GiftBtn/Icon |
| R77 | 92511583084759 | 445 x 224 | Featured/KoiAK |
| R74 | 90610499689542 | 178 x 178 | GiftBtn/Face |
| R78 | 134648869925855 | 305 x 273 | Featured/KoiPistol |
| R79 | 75409086414825 | 1024 x 899 | GemConfirm/Panel |
| R82 | 108736973715451 | 532 x 152 | CancelBtn/Face |
| R81 | 94935050605791 | 80 x 80 | Price/GemIcon |
| R80 | 100897509682604 | 296 x 296 | Tile/Item |
| R84 | 120007759422042 | 72 x 72 | BuyBtn/GemIcon |
| R83 | 125848498866260 | 532 x 152 | BuyBtn/Face |
| R89 | 72285993361109 | 284 x 108 | OpenBtn/Face |
| R90 | 138446829205830 | 172 x 172 | ToastGift/Icon |
| R86 | 92885320445182 | 236 x 96 | GiftBtn/Face |
| R85 | 101313230184535 | 963 x 1024 | GiftPicker/Panel |
| R87 | 95892798178330 | 1024 x 134 | ToastGift/Panel |
| K_Plate_Common | 140688739996964 | 521 x 695 | template (Kit) |
| K_SELC2 | 100578470023198 | 356 x 132 | template (Kit) |
| K_FACEC2 | 95329302008173 | 356 x 132 | template (Kit) |
| K_PlateWide_Common | 138856106755476 | 1024 x 641 | template (Kit) |
| K_Face_Common | 136917313585089 | 541 x 702 | template (Kit) |
| K_Plate_Uncommon | 136918945568342 | 521 x 695 | template (Kit) |
| K_FaceWide_Common | 109653774066715 | 1024 x 637 | template (Kit) |
| K_PlateWide_Uncommon | 102871870834860 | 1024 x 641 | template (Kit) |
| K_FaceWide_Uncommon | 99406546859008 | 1024 x 637 | template (Kit) |
| K_Face_Uncommon | 79767664517122 | 541 x 702 | template (Kit) |
| K_PlateWide_Rare | 112874206892807 | 1024 x 641 | template (Kit) |
| K_Face_Rare | 124149035172178 | 541 x 702 | template (Kit) |
| K_Plate_Rare | 90559314353964 | 521 x 695 | template (Kit) |
| K_Plate_Epic | 130727598083070 | 521 x 695 | template (Kit) |
| K_FaceWide_Rare | 83755131715385 | 1024 x 637 | template (Kit) |
| K_Face_Epic | 126667257947978 | 541 x 702 | template (Kit) |
| K_PlateWide_Epic | 134526134207543 | 1024 x 641 | template (Kit) |
| K_FaceWide_Epic | 102869129255566 | 1024 x 637 | template (Kit) |
| K_Plate_Legendary | 113719303890367 | 521 x 695 | template (Kit) |
| K_Face_Legendary | 130488451118832 | 541 x 702 | template (Kit) |
| K_PlateWide_Legendary | 129206126707408 | 1024 x 641 | template (Kit) |
| K_FeatPanel | 130155436528270 | 1024 x 957 | template (Kit) |
| K_FaceWide_Legendary | 119575287827801 | 1024 x 637 | template (Kit) |
| K_FeatBase | 122730558957813 | 1024 x 959 | template (Kit) |
| K_TagLegendary | 111574584744603 | 266 x 90 | template (Kit) |
| K_FeatPanelMask | 122498698127502 | 1024 x 957 | template (Kit) |

## 3. Studio

### Done (2026-11-12, WIP Edit; studio 8d7e5f7d… until ~01:36Z, then 0303b932…)

| when (Z) | step | result |
|---|---|---|
| 01:28 | upload `K_ShineLegendary`, `K_ShineWideLegendary` | 105045300793228, 87482918086256 (`upl_20.json`; 83 uploads in all) |
| 01:29 | stage `ShopV2ImportStage.PlanTemplate` | 22,114 / 2047239907 (= `code/stage_plan_template.txt`) |
| 01:29 | build `StarterGui.UI.Drafts.WeaponShopScreen_Page` | build source 42,135 / 1051137355; Frame 100, ImageButton 14, ImageLabel 114, TextLabel 58; anchors not 0.5: 0; no missing assets |
| 01:31 | post-build (`code/post_template_filled.lua` 11,116 / 1593938195) | 289 GuiObjects: Frame 100, ImageButton 14, ImageLabel 114, ScrollingFrame 2, TextBox 1, TextLabel 58; 58 FitLine constraints removed; 12 splats Crop; 59 Pose; anchors not 0.5: 1 (OldPrice.Strike, the E4 rule) |
| 02:14 | 11-size checks (`stage_out/check_WeaponShopScreen_Page_call.lua`) | design overlaps 0; iPhone SE … 4K: off = none, new overlaps = none; inner: plan 286, checked 286, worst 0.00 px, none missing; labels 58, squeezed none; ImageLabel without image: only `Templates.PlayerRow.Headshot` (runtime) |
| 02:15 | Edit captures (`stage_out/preview_0.lua`, scroll 1080; then removed) | `check/studio_screen1.jpg`, `check/studio_screen2.jpg` (also `../captures/shop2-import_template_screen1/2.jpg`): match Figma |
| 02:25 | stage `ShopV2ImportStage.PlanImport` (2 chunks) | 45,612 / 1312552989 (= `code/stage_plan_import.txt`) |
| 02:26 | build `StarterGui.UI.Drafts.ShopScreen_PageImport` | build source 65,389 / 3139476163; CanvasGroup 1, Frame 145, ImageButton 44, ImageLabel 257, TextLabel 134 (581 parts); anchors not 0.5: 0 |
| 02:27 | post-build (`code/post_import.lua` 916 / 1146559992) | 134 FitLine constraints removed; 25 splats Crop; Note; Enabled false |
| 02:28 | 11-size checks (`stage_out/check_ShopScreen_PageImport_call.lua`) | design overlaps 45 (Figma's: splats / pattern under the sections); iPhone SE … 4K: off none, new overlaps none; inner: plan 581, checked 581, worst 0.00 px, none missing, no blank pictures; labels 134, squeezed none |
| 02:31–02:34 | stage `ShopV2ImportStage.ShopLayoutV2` (4 chunks) | 85,333 / 64037500 |
| 02:34 | **push** `LC.Screens.ShopPage.ShopLayout` v2 (`stage_out/push_layout_call.lua`) | was the v1 copy 63,875 / 1800575136 → **85,333 / 64037500**; compiled; read back equal |
| 02:36 | stage `ShopPageLayoutSpec` (2 chunks); **create** `ServerStorage.Tests.Shop["ShopPageLayout.spec"]` (`stage_out/push_spec_call.lua`) | **27,177 / 225461896** (new) |
| 02:37 | run `Shop/ShopPageLayout` | 15 passed, 2 failed: the TV page canvas 1987 vs 1987.2 (UDim Offset is a whole number, Roblox truncates) and Featured.GiftBtn 39.9–42.2 pt on the phones with the top bar cleared (the cards' gift squares and the Featured price grow to 44 pt; it did not) |
| 02:42 | **fix 1** as checked hunks (`stage_out/push_fix1_call.lua`): canvas `math.ceil(PH * px - 1e-6)`; Featured gift `grow(…, "Top")`; the spec's three canvas checks expect the ceil | ShopLayout **85,466 / 202144911**; ShopPageLayout.spec **27,266 / 2642327464** |
| 02:42 | re-run `Shop/ShopPageLayout` | **TESTS PASSED: 17 passed, 0 failed, 0 skipped (4960 ms)**; no rig left |
| 02:42 | remove `ServerStorage.ShopV2ImportStage` (mine, non-Archivable; 4 StringValues) | removed |

### The round trip in a combined run (03:59 / 04:01Z, found by shop2-page) — fix 2, confirmed 04:28Z

`Shop/ShopPage` (shop2-page's ShopPage.spec + this ShopPageLayout.spec in one run) failed this spec's round trip
"phone -> PC -> 21:9 -> tablet -> PC: every authored part back" now and then: Featured.Title one run,
Featured.Price.BuyBtn.Label another; alone it passed 17 / 17 (02:42Z). shop2-page's code cannot reach this spec's
clone (no CollectionService / DescendantAdded / Heartbeat hooks, no ShopLayout module writes; its BaseSize writes are on
its own clone). Cause (by the code; to be confirmed): ShopLayout's restore calls UiScale.FitLine on FitLine labels, and
FitLine draws a label whose parent reports a tall enough on-screen height (the Studio window; a reparent not laid out
yet) in its BigText form: Size = BaseSize / k plus a UIScale "BigText" of k. It looks the same, but the raw Size
differs, and the round trip compared raw Size. **Fix 2 (spec only; ShopLayout unchanged):** the round trip compares the
drawn size (Size x BigText scale, float tolerance) and names each changed property (old -> new, BaseSize, BigText).
ShopPageLayout.spec 27,266 / 2642327464 -> **29,311 / 4273278697** as 5 checked hunks (`stage_out/push_fix2_call.lua`,
`stage_out/hunks_spec2.json`; the Studio version rebuilt locally in `stage_out/spec_studio_27266.lua`). In the lead's
slot (04:27–04:28Z, lock released 04:28:27): **pushed** (29,311 / 4273278697, read back equal); `Shop/ShopPageLayout`
**17 / 17** (5.9 s) and **17 / 17** (4.5 s); `Shop/ShopPage` (both specs in one run) **44 / 44** (7.5 s); no rig left.
Read-only probe: the draft's 58 labels carry no BaseSize attribute and no BigText (Featured.Title Size {0.4818, 0},
{0.1012, 0}); `UI.WeaponShopScreen` still Version ShopFinal (not swapped): a changed template is ruled out; the disabled
draft has real AbsoluteSizes (Title 175 x 34 px), as the FitLine explanation needs.

Paused 00:18–01:01Z (the lead: "Pause the Shop"); Studio in tps-polish's playtest 01:36–02:12Z. Before the pause the
only Studio calls were the picture uploads (§2) and one read-only check of `ServerStorage.ShopImportStage` at 23:32Z:
Builder 16,661 / 1692884894, which the build calls reuse.

### The plan (steps 1–4 and 6 for the template done above; each step in its own `.studio_lock` window)

| # | step | source (bytes / checksum) | call |
|---|---|---|---|
| 1 | upload `final/K_ShineLegendary.png`, `final/K_ShineWideLegendary.png`; merge into `uploads.json`; `python3 gen_parts.py` + `python3 make_calls.py template` | — | upload_image (≤ 2) |
| 2 | stage the template plan | `stage_out/PlanTemplate_1.lua` (re-stage if step 1 changes it) | 1 |
| 3 | build `Drafts.WeaponShopScreen_Page` | `stage_out/build_template_call.lua` (stale until step 1) | 1 |
| 4 | post-build | `code/post_template_filled.lua` 11,116 / 1593938195 | 1 |
| 5 | stage + build `Drafts.ShopScreen_PageImport`, post-build | `PlanImport_1/2`, `build_import_call.lua` (build 65,389 / 3139476163), `code/post_import.lua` | 4 |
| 6 | 11-size checks for both; captures of screen 1 + 2 | `check/checks_fn.lua`, `check/preview.lua` (SCROLL 0 / 1080, then CLEAN) | ~6 |
| 7 | push `LC.Screens.ShopPage.ShopLayout` v2 | **85,333 / 64037500**: `ShopLayoutV2_1..4` + `push_layout_call.lua` (refuses unless the current source is still the v1 copy 63,875 / 1800575136) | 5 |
| 8 | create `ServerStorage.Tests.Shop["ShopPageLayout.spec"]` | **27,177 / 225461896**: `ShopPageLayoutSpec_1/2` + `push_spec_call.lua` | 3 |
| 9 | run `Shop/ShopPageLayout` (filtered only) | `run_spec_call.lua` / `read_spec_call.lua` | 2 |

ShopLayout v2 since the first draft (82,625 / 3618530404): `Adopt(card)` / `Release(card)` from shop2-page's binder
conventions (an adopted card's parts are snapshot, `Rest(part)` gives the mode's rest: the touch box on phone /
tablet, the binder's box on the board; `Inspect().Adopted` counts them); ScrollTo / Follow / SectionAt use
`T.PageScroll.Margin` (ShopMotion: 56) before `HeadClear`; the board branch of `Card()` also drops its rest records.
The spec gained the test "Adopt / Release: a card cloned in on the phone …" and the Destroy check expects
`ScrollingEnabled == true` (the template's own value).

## 4. Files (local copies, `build/import/`)

| file | what |
|---|---|
| `make_params.py` -> `params.json` | the planner's params (renames, moves, keep / flatten, scoped card / state names, dedupe) |
| `make_planner_dd.py` -> `planner_dd.js`, `fill_dd.py`, `minify.py` | the dedupe planner, its filler, the use_figma minifier |
| `plan_raw.lua` (MATCH 44268 / 972566880), `fix_plan.py` -> `plan_fixed.lua` | the planner's plan; text boxes widened / centred |
| `prepare.json`, `post_prepare.py` -> `code/plan_import.lua` | pictures + the raw import's plan |
| `make_template.py` -> `code/plan_template.lua`, `template_info.json` | the runtime template's plan (CONTRACT §3) |
| `code/builder_dd.lua` | 11-05's builder_min with `DW, DH = META.DW or 1920, META.DH or 1080` (the 2160 board) |
| `gen_parts.py` -> `code/build_import.lua`, `code/build_template.lua` | complete build sources (checked against Studio's join) |
| `stage2.py` -> `stage_out/*`, `make_calls.py` | no-HTTP staging (StringValues in ServerStorage.ShopV2ImportStage) + build calls |
| `code/post_import.lua`, `code/post_template.lua` (+ `_filled`) | post-build steps |
| `check/checks_fn.lua`, `check/preview.lua` | 11-size probe + box-by-box check; the Edit preview for captures |
| `check/luau_blocks.py` | local syntax guard (no Luau on this Mac): () [] {} and block / end pairing incl. Luau if-expressions; v1 passes, mutations caught 20 / 20 |
| `make_check_calls.py` -> `stage_out/check_<draft>_call.lua` | the 11-size check calls (checks_fn inlined; report on an attribute of the staging folder) |
| `after_upload.sh`, `upl_20.json` | the 2 shine uploads merged, `build_template.lua` + its call regenerated |
| `stage_out/preview_0 / _1080 / _clean.lua` | the capture preview (skins from their asset ids, so it needs no import draft) |
| `stage_out/push_fix1_call.lua`, `stage_out/hunks_fix1.json` | fix 1 as checked hunks (old / new sums of both scripts) |
| `check/studio_screen1.jpg`, `check/studio_screen2.jpg` | the template's Edit captures (first and second screen) |
| `code/ShopLayout.lua`, `code/ShopPageLayout.spec.lua`, `pull/ShopLayout_v1_mirror.lua` | ShopLayout v2 + its spec; the v1 copy it replaced |
| `kit/`, `final/`, `raw/`, `dl/`, `figma/` | Kit cuts + meta, upload pictures, raw images, exports, Figma renders |
