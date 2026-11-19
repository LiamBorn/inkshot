# FinalShop import → `Drafts.ShopScreen_Import` + the runtime template `Drafts.WeaponShopScreen_Final`

2026-11-04, session **shop-import** of the Shop build (lead "Detailed Shop Plan with videos"; contract
`../CONTRACT.md` §3). Skill: `~/.claude/skills/figma-roblox-ui-import` (with `--board`), run without HTTP into Studio.

**Asked:** import Figma **FinalShop `1598:738`** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm`, page InkShot) into
`StarterGui.UI.Drafts.ShopScreen_Import` with the board taken from `Base Color` `1598:739`, then build the runtime
template `StarterGui.UI.Drafts.WeaponShopScreen_Final` with exactly the tree and names of CONTRACT §3, scaled for
phone, tablet, console and PC, AnchorPoint 0.5 / 0.5, Scale units, checked at the importer's 11 sizes.

**Status:** both built and checked in WIP (Edit mode only, no playtest, no suite). Neither is live: `UI.WeaponShopScreen`
is untouched (the lead swaps). Both ScreenGuis are `Enabled = false`.

## 1. The Figma side

- **FinalShop `1598:738`**: a 1920 × 1080 GROUP at (−8672, 11310) on InkShot; board = `Base Color` (same box). Bounds
  re-read after the export: unchanged. **The user's frame was not edited.**
- Planner sheet + plan store on a TEMP page `1683:38` (176 parts, 76 pictures; plan hash MATCH, 13,537 chars), plus a
  **Kit** frame `1687:38` of clones for the template's extra pictures (the selected faces with the halftone baked in,
  the Featured border + art as one picture, the turned −30 % sticker) and the exact splat / panel geometry. The TEMP page
  was **deleted by its id** at 17:17; `.figma_lock` taken 17:08, released 17:17.
- **2× export without the numeric scale parameter:** this session's `download_assets` sends `defaultScale` as a string
  (refused), and the default export caps at 4096 px (the 4640 px sheet came back at 0.88×). The sheet was copied into
  three bands rescaled ×2 (`node.rescale(2)`, each < 4096 px), exported at native size and stitched (`sheet.png`
  3860 × 9280); check vs Figma's own 1× export: mean |diff| 0.18 / 255.

## 2. Studio: what was built

### `Drafts.ShopScreen_Import` (the raw import, Figma's structure)

Frame 46, ImageButton 10, ImageLabel 76, TextLabel 44 (+ Screen, Board); anchors not 0.5: 0; no missing assets.
Sections on the Board: `BaseColor`, `Pattern`, `SplatsBehind`, `Gems`, `Coins`, `BackBtn`, `Featured`, `DailyDeals`,
`CurrencyPacks` (the "Store Menu" wrapper promoted). The hidden `SelectedBuy` groups are imported hidden (turned −2 /
−2.1, with `Panel`, `BuyTexture`, `SplatBuy`, `Label`).

### `Drafts.WeaponShopScreen_Final` (the runtime template, CONTRACT §3)

Frame 45 (+ Screen, Board), ImageButton 10, ImageLabel 83, TextLabel 46; 56 `Pose` UIScales; anchors not 0.5: 1 =
`OldPrice.Strike` (0, 0.5, by contract for E4). ScreenGui: `Enabled` false, `IgnoreGuiInset` true, `ResetOnSpawn`
false, `ZIndexBehavior` Sibling, `ScreenInsets` DeviceSafeInsets, `DisplayOrder` 0 (= the live `UI.WeaponShopScreen`,
copied); attributes `Version = "ShopFinal"`, `Figma = "Splatoon UI › InkShot › FinalShop (1598:738)"`,
`DesignWidth = 1920`, `DesignHeight = 1080`, `Note`.

```
WeaponShopScreen_Final (+ Scaler LocalScript)
└ Screen
  ├ Background            Frame #C05CFF, full screen (ZIndex 0) > Pattern (ImageLabel, ScaleType Crop, full screen)
  ├ Board                 1920 x 1080, aspect-locked 16:9, centred (+ Pose)
  │ ├ SplatsBehind        SplatTopLeft / SplatTopRight / SplatBottomRight: white splat, ImageColor3 #49F365, Crop, Rotation 18 / 0 / -10
  │ ├ Featured            box (81, 97, 871.68 x 814.08) = the card (the Border vector) (+ Pose)
  │ │ ├ Art               K_ART: white border + its 17 px shadow + the Chronos art, one picture (909 x 851 incl. shadow)
  │ │ ├ SplatOnBorder     white splat #49F365, Rotation 40, over Art, under the text
  │ │ ├ FeaturedTag       Shape (pink tag picture), Label "FEATURED" (+ Pose)
  │ │ ├ Title "CHRONOS", Subtitle "DARK EVO. SKIN", RarityTag (Shape, Label "LEGENDARY", + Pose), Includes
  │ │ ├ Timer             Pill (ImageLabel, native #262626 fill + UICorner, no image), Clock (#F5B83A), Label (+ Pose)
  │ │ └ Price (+ Pose)
  │ │   ├ BuyBtn          the price button (below) (+ Pose)
  │ │   ├ OldPrice        Rotation -8: Label "3,600" (Montserrat Black #8A8A8A), Strike (Frame #8A8A8A, AnchorPoint 0, 0.5) (+ Pose)
  │ │   └ Discount        Shape (the pink sticker, art already turned 2 deg, Rotation 0, ImageColor3 #F3496E), Label "-30%" Rotation -2 (+ Pose)
  │ ├ DailyDeals          Header (Shape, Label "DAILY DEALS", + Pose), Refresh, Card1, Card2, Card3 (+ Pose)
  │ ├ CurrencyPacks       Header (Shape, Label "CURRENCY PACKS", + Pose), Card1, Card2, Card3 (+ Pose)
  │ ├ Left                BackBtn (ImageButton: Face #FF3D5E, Label "BACK", Pose) (+ Pose)
  │ ├ Right (+ Pose)      Coins, Gems: Holder (#0E0E0E at 0.1), PlusBtn (ImageButton > Art, + Pose), Count (+ Pose),
  │ │                     Icon (+ Pose; the gem turned 15), Gain "+500" (hidden) (+ Pose on Coins / Gems)
  │ ├ Toast               TextLabel, hidden, text "", white + a 3 px #1B1B1B stroke, board bottom centre (960, 1012) 1000 x 41.6 (+ Pose)
  │ ├ FlyLayer            the whole board, transparent, ZIndex 100, ClipsDescendants false
  │ └ FocusRing           hidden, ZIndex 90: the Featured price box + 8 px, white 4 px ring (UIStroke Outer, corner 16)
  │                       > Glow (a #49F365 10 px band at 0.55 just outside the white ring) (+ Pose)
  └ Templates             Frame, Visible false: Gem (the gem icon, Rotation 15), Tags > "EPIC", "NEW", "POPULAR", "BEST VALUE" (Shape + Label each)
```

**A card** (`DailyDeals.CardN` / `CurrencyPacks.CardN`, box = its plate, 258.4 × 345.1): `Plate` (white plate tinted
#44BE5A / #4467BE / #7844BE), `Face` (Frame at +3.8, +4.1, 250.73 × 336.88, + Pose) > `Art` (the coloured face with its
2 px shadow), `Shade` (the #151515 fade), `Item` (the item art, + Pose); `Tag` (Shape, Label, + Pose); `Name`, `Sub`;
`BuyBtn`; `Pose`. Tags as in Figma: deals EPIC / — / NEW, packs — / POPULAR / BEST VALUE. **The two cards without a
tag carry a hidden placeholder** (deals Card2: the EPIC look at Card1's spot; packs Card1: the POPULAR look at Card2's).

**A price button** (`BuyBtn`, the Featured's too): ImageButton, transparent, box = the flat button (Featured 255 × 70,
cards 191.4 × 51.5), resting flat (Rotation 0), children in draw order:
- `Face` — the flat yellow panel with its baked drop shadow, **a white-bodied picture tinted #FFC25A** (ImageColor3
  reproduces the Figma colour exactly; its shadow stays black).
- `SelectedFace` — the same panel with the bold halftone baked in (Figma `Buy Texture`, 25 %), **same box as Face**,
  ImageTransparency 1.
- `OwnedFace` — the Face picture tinted **#1B1B1B**, Visible false (✓ OWNED; SOON's grey = another ImageColor3).
- `Splat` — the user's yellow price splat (white splat tinted #FFC25A, ScaleType Crop = Figma FILL), ImageTransparency
  1, at its Figma spot in the panel's own frame: **cards** centre (−6.88, 25.03) from the button's top-left, 70 × 73.02,
  **Rotation −33.57**; **Featured** (−3.89, 36.51), 97.83 × 95.69, **Rotation −41.39**. With the BuyBtn turned −2.15 /
  −2 (the selected look) the total turn is Figma's 35.72 / 43.39 deg. It sits under `Label`; no UIScale (ShopInk adds
  its own "InkLand").
- `Label` — "R$ 2,500", FredokaOne, black, 170 (cards) / 220 (Featured) wide.
- `Pose` (UIScale 1).
The selected look = BuyBtn.Rotation −2.15 (cards) / −2 (Featured) + SelectedFace in + Splat stamped (checked against the
user's all-selected Figma render: `check/selected_closeup.jpg`). Figma turns the selected panel about a point ~1 px from
the flat panel's centre; Roblox turns about the centre, so the selected panel lands within 1 px of Figma's.

### Notes for the binder / layout / ink sessions

- **`Name` is a child's name on every card** (CONTRACT): `card.Name` is the card's own name string; use
  `card:FindFirstChild("Name")`. (`Face` exists twice: the card's Frame and each BuyBtn's ImageLabel.)
- Texts are FredokaOne at 1.155 × Figma size (TextScaled, one-line `FitLine`; the Scaler grows big lines past 100 px with
  a `BigText` UIScale). The old price is Montserrat Black (weight Heavy). Text boxes were widened for longer copy:
  Title 420, Subtitle / Includes 380 (left edges kept), Timer label 160, Refresh 220, headers 260, price labels 220 /
  170, card names and sub lines 230 centred on their Figma text centres, Gems count 118, BACK 200. One label is
  narrower instead: **BEST VALUE** (the 3,000 pack's tag, and its `Templates.Tags` copy) is 106 px wide in its 121 px
  tag, because FredokaOne ran it to the tag's edges (0.3 px margin); TextScaled now keeps the ~7.5 px inset POPULAR has
  (lead's nit, 2026-11-04; also applied to the raw import).
- Texts don't carry `Pose` (a second UIScale would fight the Scaler's `BigText`), except the counters' `Count` (the
  ×1.08 bump) and the Toast; animate the others by Position / transparency, or through their parent's Pose.
- `Gain`: left edge at the icon's x + 20 % of its width, top 6 px under the holder (the preview's spot), Figma 27 px.
- `Background` is on `Screen` (inside DeviceSafeInsets); on notched phones the layout may want it to reach under the
  insets.
- `Featured.Art` is the reference game's Chronos (D2 stand-in) and every card item is the Sandino Beanie placeholder
  (D28): swap `Image` when renders exist; the copy (CHRONOS, CACTUS GUN, R$ 2,500, 999,999 …) is Figma's sample text.

## 3. Pictures → asset ids

76 sheet pictures → 37 by prepare.py (duplicates and render-noise twins merged), then 10 replaced by shared white
pictures + tints (splats, faces) and 7 extras made → **34 uploads** (all `upload_image` from `http://127.0.0.1:8962`,
which works although Studio's HttpService refuses localhost). `uploads.json` / `assets.json` hold the keys.

| Key | Asset id | px | What | Used by |
|---|---|---|---|---|
| R1 | 78746194294985 | 1024 × 576 | Pattern (shapes over the purple) | Background.Pattern (both) |
| R5 / R8 | 138792083254063 / 84243658160584 | 392 × 92 / 390 × 90 | counter holders, white | Gems / Coins.Holder (tint #0E0E0E) |
| R6 / R9 | 117373718108740 / 83477828329131 | 74 × 74 | the "+" buttons (flattened) | Gems / Coins.PlusBtn.Art |
| R7 | 136366662359174 | 100 × 100 | gem icon | Gems.Icon, Templates.Gem |
| R10 | 93848657319439 | 256 × 256 | coin icon (Figma source image) | Coins.Icon |
| R11 | 125839059327353 | 536 × 172 | BACK panel, white | BackBtn.Face (tint #FF3D5E) |
| R12 / R13 | 114753223430204 / 102720310329882 | 1024 × 959 / 957 | Featured border / art | import only (Border, Art) |
| R15 / R16 | 70690908074171 / 81165907497610 | 382 × 110 | FEATURED / LEGENDARY tags | FeaturedTag.Shape / RarityTag.Shape |
| R17 | 95532265097832 | 50 × 50 | clock, white | Timer.Clock (tint #F5B83A) |
| R20 / R30 | 72694186017701 / 85867761697495 | 514 × 146 / 388 × 108 | `Buy Texture` alone | import only (SelectedBuy.BuyTexture) |
| R22 | 83519199078420 | 162 × 64 | −30 % sticker panel, white, upright | import only |
| R23 | 118308422909717 | 606 × 110 | header panel | DailyDeals / CurrencyPacks.Header.Shape |
| R24 | 126293918030671 | 522 × 696 | card plate, white | CardN.Plate (tinted) |
| R25 / R34 / R42 | 121789299491576 / 76764915922457 / 122926624713866 | 530 × 702 | card faces green / blue / purple | CardN.Face.Art |
| R26 | 138593579235662 | 506 × 678 | card shade | CardN.Face.Shade |
| R27 | 79204804223139 | 143 × 151 | Sandino Beanie (Figma source image) | CardN.Face.Item |
| R32 / R49 / R67 / R76 | 91023804818279 / 110045079065238 / 139118891088321 / 79736123031045 | 238 × 90 / 92, 266 × 90 | tags EPIC / NEW / POPULAR / BEST VALUE | CardN.Tag.Shape, Templates.Tags |
| K_SPLAT | 97457283276672 | 512 × 512 | the Map Voting voter splat (`c0c1118a`), white | every splat (tinted) |
| K_FACEF / K_FACEC | 117600527831101 / 90988929643031 | 538 × 168 / 412 × 132 | price faces, white body + black shadow | BuyBtn.Face / OwnedFace; import Face + SelectedBuy.Panel |
| K_SELF / K_SELC | 82097408062218 / 109153961154315 | 538 × 168 / 412 × 132 | selected faces (halftone baked) | BuyBtn.SelectedFace |
| K_ART | 95848255658199 | 1024 × 959 | Featured border + shadow + art | Featured.Art (template) |
| K_DISC | 119101909831163 | 164 × 70 | −30 % panel turned 2 deg, white | Discount.Shape (template, tint #F3496E) |

## 4. Pipeline (no HTTP into Studio, CONTRACT §2.1)

1. `make_params.py` → `params.json` (renames, the Store Menu wrapper promoted, `keep` the corner splats, `flatten` the
   "+" buttons); `fill_planner.py` sheet mode with `--store` (compacted to 26 KB) → `rects.txt`, `plan_raw.lua`
   (plan_hash MATCH 13537 / 3067726127).
2. Kit + 2× bands on the TEMP page → `sheet.png`, `kit.png`; raw images → `raw/<sha1[:8]>.png`.
3. `fix_plan.py` (text boxes) → `prepare.py` (76 → 37) → `post_prepare.py` (extras + the import's splat / face swaps).
4. Uploads (batches of 5) → `uploads.json`; `gen_parts.py` → `code/plan_import.lua` + `code/assets_import.lua`.
5. Studio staging: `stage.py` writes the execute_luau code that puts a file into a StringValue under
   `ServerStorage.ShopImportStage`; each run checks length + `(h*31+byte) % 2^32` before `loadstring`.

| File (local copy) | bytes | checksum |
|---|---|---|
| `code/builder_min.lua` (the skill's builder.lua, full-line comments dropped) | 16661 | 1692884894 |
| `code/plan_import.lua` | 14058 | 2960134069 |
| `code/plan_template.lua` (`make_template.py`) | 14494 | 2975232453 |
| `code/post_import.lua` / `code/post_template.lua` | 996 / 4520 | 3319320877 / 4276596204 |
| `check/probe_fn.lua` / `check/inner_fn.lua` / `check/dump_fn.lua` | 4662 / 3413 / 2639 | 3796163823 / 2186271167 / 2526290343 |

## 5. Checks (Studio Edit mode, filtered work only)

| | ShopScreen_Import | WeaponShopScreen_Final |
|---|---|---|
| 11 sizes (iPhone SE … 4K): off screen | none | none |
| new overlaps vs the design's own | none | none |
| max section error vs Figma at 1080p | 0.00 px | 0.00 px |
| labels / squeezed | 44 / none | 42 / none |
| inner: parts, worst box error | 176 / 0.00 px | 184 / 0.00 px |
| ImageLabels without an image | none | `Timer.Pill` (native fill, by design) |

- `inner_fn.lua` is **rotation-aware** now: under a turned frame Roblox reports a child at its centre turned about the
  parent's centre (the old check reported distance × sin θ, e.g. 3.15 px for SplatBuy under the −2° SelectedBuy).
- **Capture:** Studio wasn't drawing (screen_capture timed out 3 times; CONTRACT §2.5). A layout dump confirmed the
  pictures, tints, Crop and turns, so `compare.jpg` stacks the Figma render over a redraw of the built layout with the
  uploaded PNGs and Studio's fonts (`check/redraw_plan.py`): mean |diff| 2.5 / 255 (text anti-aliasing).
  `compare_import.jpg` is the same for the raw import; `check/selected_closeup.jpg` = the selected look vs Figma.
  A real Studio capture is still owed when Studio draws.

## 6. Not done / open

- Not live, no binder wiring (the lead's swap); no playtest, no suite (not mine).
- The Studio capture (above). Placeholder art: Chronos (D2), Sandino Beanie (D28).
- `ServerStorage.ShopImportStage` (StringValues: the staged builder, both plans, the probe / inner / dump functions) is
  **kept for now** so a requested template change can be rebuilt without re-sending ~30 KB; delete the folder once the
  template is final (nothing reads it; the local copies in `code/` and `check/` rebuild it with `stage.py`).
- Picture fetch check owed: while Studio isn't drawing it fetches nothing (all 34 ids report `None`); when it draws,
  preload ImageLabels holding the 34 ids and re-upload any that fail (the 1/255-nudged copy trick).
