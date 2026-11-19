# FInalInventory import (Figma 1606:1144 → Studio), 2026-11-04

The request (2026-11-04, the user): "Look at the entire plan and implement it into Studio 1. Make sure to import this frame
from Figma into Studio, make sure its scaled for all devices Mobile, Console, and PC 2. Make sure all the features that
are from the plan are working with Studio", then "Open up multiple chats/worktrees to speed up the process". This import
is the inv-import session's part (`../final_inventory/build/CONTRACT.md` §2 / §3): the Figma import plus the runtime
template; the binder, ink, layout, specs and the swap belong to the other sessions.

- **Node:** Figma "Splatoon UI" (`6bTQxv11dp3IMSu63qjgwm`) › InkShot › GROUP **FInalInventory** `1606:1144` (1920 × 1080
  at −6587, 11300; the board is its `Base Color` rect `1606:1145`, plan D24). No page-level overlays lie over it.
  Bounds re-read after the export: unchanged.
- **Left out:** the Roblox top bar mock `Roblox Topbar (Core UI)` `1620:1444` (Roblox draws its own).
- **Not in the frame any more:** the pop-up's border splat (`Splats On Border` `1637:51`, PLAN §5d / CONTRACT §3
  `Popup.BorderSplat`) is gone from CrateOpening (the node id no longer exists; the plan's figma_picks render still
  shows it). Following the frame as it is now (the lead's call), neither draft has a border splat.
- **Built:** `StarterGui.UI.Drafts.InventoryScreen_FinalImport` in WIP (Enabled = false). Results below.
- The runtime template the binder uses is `Drafts.InventoryScreen_Final`, built by `../final_inventory/build/import/
  template.lua` (record: `../final_inventory/build/import/README.md`).

## Tree (the import; what each part is)

```
InventoryScreen_FinalImport  ScreenGui  DesignWidth 1920, DesignHeight 1080, Figma "1606:1144 FInalInventory"
  Scaler                     LocalScript (the importer's standard one)
  Screen
    Background               Base Color #FF5C5C (BaseColor, native) + Pattern (picture, Crop): moved to the Screen,
                             fills it at any aspect (post_build.lua)
    Board                    the 1920 x 1080 board, 16:9 aspect lock
      SplatsBehind           TopRight / BottomRight / BottomLeft: the white voter splat, #49F365, Rotation -12 / -10 / 18
      Empty  (hidden)        Title {Shadow, Text} "No crates yet", Sub, ShopBtn {Art, Label "SHOP"}
      Popup                  CrateOpening: Box, CloseBtn {Art (red X splat), X}, Art (Koi), Owned "x7", Title "Koi
                             Crate", ContentsBtn {Art, Label}, Desc (hidden) {Bg, Label}, Open1..Open3 {Art, Label}
                             and the user's hidden selected states as drawn: Open1Selected (turned 2°), Open2Selected,
                             Open3Selected, ContentsSelected (turned 2°) {Art, Texture, Splat, Label}
      Grid                   Row1 { Card1..Card5 }, Row2 { Card6, Card7, Card8..Card10 (hidden as in Figma) }
        CardN  ImageButton   Plate (white, tinted), Face (its 0,2,r6 shadow baked), Shade, [Texture: card 2 + the
                             hidden Selected card 10], Count {Art (green splat), Label "xN"}, ItemName, Subtitle, Art
      Left                   BackBtn {Art (white, #FF3D5E), Label "BACK"}
      Right                  Coins / Gems {Holder, PlusBtn {Art, Plus}, Amount "999,999", Icon}
```

## Buttons and recolouring

- ImageButtons: Card1..Card10, CloseBtn, ContentsBtn, Open1..Open3, BackBtn, the two PlusBtn, ShopBtn.
- White pictures with ImageColor3 (recolour in Studio): every card Plate, BACK, the Desc Bg, both Holders and "+"
  glyphs, and every splat (corner splats, counts, the X, the selected states' splats): the shared voter splat
  `130896131250780` (FinalSettings' 384 px upload of the same Figma image `c0c1118a`, pixel-identical) at its exact
  Figma rect and turn, ScaleType Crop as Figma FILLs it.
- Pictures in colour (shadows baked): the card faces (one per colour), the pop-up Box, the CONTENTS / amount / SHOP
  shapes. The runtime template has white copies of these (template README).

## Pictures → asset ids (`uploads.json`; `pieces.json` maps merged copies)

| Part | Asset | Key (copies) |
|---|---|---|
| every splat (corners, counts, X, selected states) | 130896131250780 | R1 R2 R3 R6 R12 (R16 R19) R24 R29 (+ 9 counts): not uploaded, reused |
| Empty.ShopBtn.Art (green, shadow) | 81175865978892 | R4 |
| Popup.Box | 93649113031180 | R5 |
| Popup.Art + Koi cards' Art (Figma's Koi picture `55fd3ef6`) | 122159265557802 | R7 (R36 R66 R71 R77) |
| ContentsBtn.Art / ContentsSelected.Art / .Texture | 83324982282280 / 115124520566163 / 117012412342219 | R8 / R22 / R23 |
| Desc.Bg (white, #2E2E2E) | 134139734667547 | R9 |
| Open*Selected.Art / .Texture | 131222382270895 / 90298137536821 | R10 (R14 R17) / R11 (R15 R18) |
| Open1..3.Art | 92318617183074 | R13 (R20 R21) |
| Background.Pattern | 106587551658859 | R25 |
| card Plate (white) | 72761593329626 | R26 (+ 9) |
| Face purple / orange / green / grey / blue | 100628348903276 / 100440549206964 / 118798774496373 / 133807221804973 / 83887367882525 | R27 (R68) / R32 (R73) / R38 / R43 / R48 (R53 R58 R63) |
| card Shade | 101794483578449 | R28 (+ 9) |
| card Texture | 139287274919124 | R34 (R75) |
| Art: Cosmic Vault / Neon Arcade / Street Paint / XP / Coin / Reroll (the Figma fills) | 115322042204599 / 79018485690502 / 85112491309744 / 135220210397084 / 86548851700660 / 123975603345765 | R30 / R41 / R46 / R51 / R56 / R61 |
| BackBtn.Art (white, #FF3D5E) | 136020789390784 | R78 |
| Coins Holder / PlusBtn.Art / Icon | 84243658160584 / 99429369803652 / 93848657319439 (= LobbyHUDNewPolished's coin) | R79 / R80 / R82 |
| Gems Holder / PlusBtn.Art / Icon | 138792083254063 / 98687008227841 / 136366662359174 | R83 / R84 / R86 |
| "+" glyph (both, white, #1A1A1A) | 113292739733879 | R81 (R85) |

86 pictures → 40 unique → 33 uploads (the 7 splat keys reuse 130896131250780). prepare.py's render-noise merges were
all the same part (Open*Selected art, Open art, Shades, same-colour Faces, the two "+" glyphs).

## Pipeline (steps and files)

| File | What |
|---|---|
| `make_params.py` → `params.json` | the planner's params (165 renames, 13 buttons, 11 flattened splat groups, SplatsBehind kept split; the top bar mock skipped) |
| `planner_tree.js` / `planner_run.js` | the tree pass / the sheet pass (TEMP page `1680:38`, sheet `1680:39`, plan store `1680:187`: deleted by id after the export) |
| `plan_raw.lua` | 180 elements, 13,653 chars, hash 1169699269 (plan_hash.py MATCH) |
| `fix_plan.py` → `plan_fixed.lua` | splats → the shared voter splat at exact rects, Pattern 1920 x 1080, texts widened / centred |
| `prepare.py` → `final/`, `pieces.json`, `plan.lua` | 86 → 40 pictures |
| `gen_build.py` → `build.lua` | 36,619 bytes, checksum 2325465779 (`--board`) |
| `post_build.lua` | FitLine caps off, Background → Screen (Crop), splats Crop |
| `probe.lua`, `inner.lua` | the 11-size checks (inner embeds plan.lua: Studio's HttpService can't reach localhost today) |
| `raw/` | the frame's 19 image fills, named by SHA-1 prefix; `dl/` = the downloads as fetched |

Studio's HttpService refused localhost on 2026-11-04, so build.lua was staged as a ModuleScript under
`ServerStorage.InvStage` with `multi_edit` (checksum checked in Studio) and run with `loadstring(stage.Source)()`,
then the stage was destroyed. `upload_image` from http://127.0.0.1:8872 worked (batches of 5; one batch closed the
connection and was resent in 2 + 3).

## Check results (Studio Edit mode, 2026-11-04)

- **Build:** `StarterGui.UI.Drafts.InventoryScreen_FinalImport built: Frame=28, ImageButton=19, ImageLabel=86,
  TextLabel=49 | anchors not 0.5,0.5: 0`, no MISSING ASSETS. post_build: 48 FitLine caps removed (the one multi-line
  label keeps its cap), Background → Screen, 18 splats Crop, 0 anchors off.
- **11 sizes** (`probe.lua`, patched to check that the Screen's Background covers the box at every size):

  ```
  design overlaps at 1080p: 94 (the open pop-up over the cards, the hidden Empty state over the grid: as drawn)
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
  texts: 48 labels, squeezed: none
  ```
- **Inner (every part vs its plan box at 1080p):** the layout dumped from Studio (`check/inner_dump.txt`) and compared
  locally (`check/inner_compare.py`, the importer's inner.lua logic; the plan can't be fetched over localhost today):
  `plan 180 parts, 182 boxes checked, worst 0.00 px, over 0.5 px: none | not found: none`; no ImageLabel without an
  image. Roblox reports AbsolutePosition of a turned frame's children at their rotated centres, so the comparison turns
  the two 2°-turned hidden states' children too (unturned it read 0.8–2.2 px there).
- **Look:** see the template's `compare.jpg` (`../final_inventory/build/import/`): the Figma render vs the runtime
  template redrawn from its Studio layout, mean difference 1.67 / 255. The Mac's screen was locked from ~18:00 EST, so
  no Edit capture and no image preload could run (Studio not drawing).
