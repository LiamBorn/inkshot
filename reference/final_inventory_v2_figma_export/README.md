# FInalInventory (pages rework) import: Figma 1606:1144 → Studio, 2026-11-11

The request (2026-11-11, the user): "Build this plan within Studio under WIP place", then "Open up multiple chats/worktrees
to speed up the process". This import is the inv2-import session's part of the FinalInventory pages build
(`../final_inventory_v2/build/CONTRACT.md` §2 / §3 / §7): the Figma import plus the runtime template; the binder, the data /
title remote, the motion data, the swap and the playtest belong to the other sessions and the lead.

- **Node:** Figma "Splatoon UI" (`6bTQxv11dp3IMSu63qjgwm`) › InkShot `863:146` › GROUP **FInalInventory** `1606:1144` (1920 x
  1080 at −6587, 11300; the board is its `Base Color` rect `1606:1145`). No page-level overlays lie over it. Bounds
  re-read after the export: unchanged (−6587, 11300.004, 1920 x 1080, 14 children).
- **Left out:** `Roblox Topbar (Core UI)` `1620:1444` (Roblox draws its own) and the parked hidden group `2004:38` (the
  CONTENTS button + its selected state the user removed on 11-11).
- **Built:** `StarterGui.UI.Drafts.InventoryScreen_PagesImport` in WIP (Enabled = false). Results below.
- **The runtime template** the binder uses is `Drafts.InventoryScreen_Pages`, built by
  `../final_inventory_v2/build/import/template.lua` (record: `../final_inventory_v2/build/import/README.md`).

## Tree (the import; what each part is)

```
InventoryScreen_PagesImport  ScreenGui  DesignWidth 1920, DesignHeight 1080, Figma "1606:1144 FInalInventory"
  Scaler                     LocalScript (the importer's standard one)
  Screen
    Background               Base Color #FF5C5C (BaseColor, native) + Pattern (picture, Crop): moved to the Screen,
                             fills it at any aspect (post_build.lua)
    Board                    the 1920 x 1080 board, 16:9 aspect lock; draw order Wells, Left, Right, Grid, Empty,
                             Popup, PagerSplats, Pager (post_build.lua)
      Wells                  Well1..Well15: the Empty Slot silhouette (white, full alpha) tinted black at
                             ImageTransparency 0.84 (= Figma's black 16 %), one per slot
      Grid                   Row1 { Card1..Card5, SelectedCard (hidden: the Selected look on the Koi slot) },
                             Row2 { Card6, Card7, SpareRare / SpareEpic (hidden spares), Card8..Card10 },
                             Row3 { Card11..Card15 }
        CardN  ImageButton   Art (the rarity body: plate, face + shadow, Shade, sunburst, checker, corner accent,
                             sparkles = the plan's 2x export, 240 x 290 at the plate's (−20, −20)), ItemName, Subtitle
                             ("Equipped" #49F365 on worn skins), Count { Art (the green voter splat), Label "xN" },
                             Item (the crate / boost / skin picture)
      Left                   BackBtn { Art (white, #FF3D5E), Label "BACK" }
      Right                  Coins / Gems { Holder, PlusBtn { Art, Plus }, Amount "999,999", Icon }
      Empty  (hidden)        Sub "Open crates and play Missions to fill it", ShopBtn { Art, Label "SHOP" } (no title)
      Popup  (hidden)        CrateOpening: Box, CloseBtn { Art (red X splat), X }, Art (crate picture), Owned "x7",
                             Title "Koi Crate", Desc (hidden) { Bg, Label }, Open1..Open3 (the centred x1 x5 x7: Art +
                             Label), the hidden selected states Open1Selected (turned 2°), Open2Selected, Open3Selected
                             { Art, Texture, Label, Splat }, SkinState (hidden) { InspectBtn, PreviewBtn (hidden),
                             EquipBtn, EquippedBtn (hidden), Rarity "Legendary · Ink Burst Rifle", Gun }
      PagerSplats (hidden)   PrevSplat / NextSplat: the pager's click splats, #F4B4B4, Rotation +14 / −14
      Pager  CanvasGroup     the Figma group's 35 % (GroupTransparency 0.65): PrevBtn (the 180°-turned square),
                             Count { Pill, Label "1/3" }, NextBtn { Box, Label ">" }
```

## Buttons and recolouring

- ImageButtons: Card1..Card15, SelectedCard, SpareRare, SpareEpic, CloseBtn, Open1..Open3, InspectBtn, PreviewBtn,
  EquipBtn, EquippedBtn, ShopBtn, BackBtn, the two PlusBtn, PrevBtn, NextBtn.
- White pictures with ImageColor3 (recolour in Studio): every splat (the shared voter splat `130896131250780` at its
  exact Figma rect and turn, ScaleType Crop), the wells (black), BACK, the Desc Bg, the coin / gem holders and "+"
  glyphs, the pager pill (#F4B4B4), EQUIP / EQUIPPED (the 11-05 white 159 x 50 shape `87882435959916`, #49F365 / #2E2E2E).
- Pictures in colour: the card bodies (one per rarity), the Selected look, the pop-up Box, INSPECT / PREVIEW, the
  amount and selected-state shapes, SHOP, the item / skin pictures, the coin / gem icons and "+" tiles.

## Pictures → asset ids (`uploads.json`; `pieces.json` maps merged copies)

| Part | Asset | Key | New / reused |
|---|---|---|---|
| every well (Well1..15) | 140570978454955 | R1 | new |
| Empty.ShopBtn.Art | 81175865978892 | R16 | reused |
| Popup.Box | 93649113031180 | R17 | reused |
| every splat (18 counts, the X, 3 selected states, 2 pager splats) | 130896131250780 | R18 | shared splat |
| Popup.Art + the Koi cards' Item (Figma's peach sample 55fd3ef6) | 122159265557802 | R19 | reused |
| Popup.Desc.Bg | 134139734667547 | R20 | reused |
| Open1..3Selected.Art | 131222382270895 | R21 | reused |
| Open1..3Selected.Texture | 90298137536821 | R22 | reused |
| Open1..3.Art | 92318617183074 | R24 | reused |
| SkinState.InspectBtn / PreviewBtn Art | 83324982282280 | R33 | reused |
| SkinState.EquipBtn / EquippedBtn Art (white, #49F365 / #2E2E2E) | 87882435959916 | R35 | reused |
| SkinState.Gun (Dragon Gate, 308 x 106) | 74726058706410 | R37 | new |
| Pager.Count.Pill (white, #F4B4B4) | 136011501296242 | R40 | new |
| Background.Pattern | 106587551658859 | R41 | reused |
| card body Epic (Card1, Card10, SpareEpic) | 125384781719541 | R42 | new |
| Card1.Item Cosmic Vault | 115322042204599 | R44 | reused |
| card body Legendary (Card2, Card8, Card9) | 104681376277833 | R45 | new |
| card body Uncommon (Card3, Card14, Card15) | 85974871726522 | R48 | new |
| Card3.Item Neon Arcade | 79018485690502 | R50 | reused |
| card body Common (Card4) | 138281118978481 | R51 | new |
| Card4.Item Street Paint | 85112491309744 | R53 | reused |
| card body Rare (Card5-7, Card11-13, SpareRare) | 133181840500495 | R54 | new |
| Card5.Item 2x XP | 135220210397084 | R56 | reused |
| SelectedCard.Art (the Selected look, Legendary) | 86654568081276 | R57 | new |
| Card6.Item 2x Coin | 86548851700660 | R62 | reused |
| Card7.Item Quest Reroll | 123975603345765 | R65 | reused |
| Card8.Item Dragon Gate | 100063184557460 | R74 | new |
| Card9.Item Wildstyle | 81086324031346 | R77 | new |
| Card10.Item Throw-Up | 114209599720339 | R80 | new |
| Card11.Item Tide Pool | 94893455284936 | R83 | new |
| Card12.Item Bubble Letters | 90369566119123 | R86 | new |
| Card13.Item Hazard Tape | 80233352026723 | R89 | new |
| Card14.Item Cherry Blossom | 106231282476586 | R92 | new |
| Card15.Item Tide | 140256033276485 | R95 | new |
| BackBtn.Art (white, #FF3D5E) | 136020789390784 | R96 | reused |
| Coins Holder / PlusBtn.Art / Plus / Icon | 84243658160584 / 99429369803652 / 113292739733879 / 93848657319439 | R97 R98 R99 R100 | reused |
| Gems Holder / PlusBtn.Art / Plus / Icon | 138792083254063 / 98687008227841 / 113292739733879 / 136366662359174 | R101 R102 R103 R104 | reused |
| (template only) Selected looks Common / Uncommon / Rare / Epic | 112767452275961 / 123523757835475 / 114832671317945 / 72707169504241 | upload/sel_*.png | new |

104 pictures → 49 unique (prepare.py) → **21 new uploads** (5 bodies + 5 Selected looks + the well + the pill + the gun +
8 skin pictures; the 4 Selected looks other than Legendary are for the template only) and **30 ids reused**: the 11-04
import's pictures where this frame's are the same (pixel diff < 0.5 / 255, `reuse_check.py`; the crate / boost pictures by
the same Figma source image SHA-1), the 11-05 template's white 159 x 50 shape for EQUIP / EQUIPPED (re-tinted vs Figma
0.13 / 255), and the shared voter splat. prepare.py's render-noise merges were all the same part (same-rarity bodies,
the selected-state art, the amount art, the two "+" glyphs).

## Pipeline (steps and files)

| File | What |
|---|---|
| `make_params.py` → `params.json` | the planner's params (213 renames, 21 buttons, 37 flattened groups (18 cards + 18 count splats + the X), 19 moves, the wells and the pager splats kept split; the top bar mock and the parked CONTENTS skipped) |
| `planner_tree.js` / `planner_run.js` | the tree pass / the sheet pass (TEMP page `2054:38`, sheet `2054:39`, plan store `2054:836`, Kit `2055:38`: deleted by the TEMP page's id after the export); `.figma_lock` held 17:48–17:56 EST |
| `plan_raw.lua` | 254 elements, 19,538 chars, hash 59561513 (plan_hash.py MATCH) |
| `fix_plan.py` → `plan_fixed.lua`, `art_keys.json` | card bodies → the plan's exports at exact boxes, wells → the full-opacity well, splats → the shared splat at exact rects, Pattern 1920 x 1080, texts centred / widened |
| `prepare.py` → `final/`, `pieces.json`, `plan.lua` | 104 → 49 pictures; then the EQUIP / EQUIPPED tints added to plan.lua |
| `reuse_check.py` → `reuse.json`, `uploads_base.json`, `upload/`, `uploads_new.json`, `make_uploads.py` → `uploads.json` | reuse by pixel diff, the 21 new uploads, the owner → id table |
| `gen_build.py` → `build.lua` | 43,643 bytes, checksum 2518470794; staged without full-line comments as two ModuleScripts (20,303 + 20,387 bytes; joined 40,691 bytes, checksum 1050195275, verified in Studio) and run with loadstring, then destroyed (`--board`) |
| `post_build.lua` | FitLine caps off, Background → Screen (Crop), splats Crop, the Board's draw order, Note |
| `probe.lua`, `dump_layout.lua` + `check/inner_compare.py` | the 11-size checks; every part's box vs the plan at 1080p (dumped in Studio, compared locally: Studio's HttpService can't reach localhost today) |
| `raw/` | the frame's image fills, named by SHA-1 prefix; `dl/` = the downloads as fetched; `kit/well_white.png` = the white well |

## Check results (Studio Edit mode, 2026-11-11)

- **Build** (2026-11-12 00:1xZ, Studio id 8d7e5f7d…): `StarterGui.UI.Drafts.InventoryScreen_PagesImport built: CanvasGroup=1,
  Frame=40, ImageButton=32, ImageLabel=104, TextLabel=77 | anchors not 0.5,0.5: 0`, no MISSING ASSETS. post_build: 76 FitLine
  caps removed (the one multi-line label keeps its cap), Background → Screen (Crop), 24 splats Crop, the Board's draw order,
  0 anchors off.
- **11 sizes** (`probe.lua`, run in a background task; the result was read from an attribute, then cleared):

  ```
  design overlaps at 1080p: 175 (the hidden pop-up, empty state and pager splats over the grid / pager: as drawn)
  iPhone SE        667x375  k=0.35 off=- new overlaps=-
  iPhone 15 safe   734x372  k=0.34 off=- new overlaps=-
  Android 20:9     844x390  k=0.36 off=- new overlaps=-
  iPad 4:3        1024x768  k=0.53 off=- new overlaps=-
  iPad Air        1180x820  k=0.61 off=- new overlaps=-
  Console 720p    1280x720  k=0.67 off=- new overlaps=-
  Steam Deck      1280x800  k=0.67 off=- new overlaps=-
  PC 1080p        1920x1080 k=1.00 off=- new overlaps=- | max section error vs Figma 0.00 px
  21:9            2560x1080 k=1.00 off=- new overlaps=-
  Ultrawide 1440  3440x1440 k=1.33 off=- new overlaps=-
  4K              3840x2160 k=2.00 off=- new overlaps=-
  texts: 77 labels, squeezed: none
  ```
  (the Background covers the box at every size: no "Background not covering")
- **Inner** (every part vs its plan box at 1080p; `dump_layout.lua` in Studio → `check/inner_dump.txt` → `check/inner_compare.py`):
  `plan 254 parts, 254 boxes checked, worst 0.01 px, over 0.5 px: none | not found: none`; no ImageLabel without an image.
- **Pictures load:** the runtime template's Edit preview (which uses the same card bodies, Selected looks, well, pill, splat,
  crate / boost and skin pictures) preloaded 133 pictures, 0 failed.
- **Look:** `../final_inventory_v2/build/import/compare.jpg` (the Figma render over the template's Edit capture, dressed like the
  frame): mean difference 5.1 / 255 (the capture's board was 1137 x 640, upscaled).

## Notes

- **Planner bug found (flatten):** a flattened group whose texts / moved layers stick out past its art (here each card's
  count splat, 33.12 px up-left of the plate) gets its Art box measured on the clone without those layers but placed
  from the original group's origin, so the planner put every card Art 33.12 px up-left. fix_plan.py sets the exact box.
- Not live, not wired: `Drafts.InventoryScreen_PagesImport` is a check draft; the game will use the runtime template.
