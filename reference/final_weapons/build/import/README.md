# FinalWeapons import: Figma `FinalWeapons` 1639:2455 → `Drafts.WeaponsScreen_Import`

2026-11-04, **wf-import** of the FinalWeapons build (lead: "Detailed Inventory plan with weapons";
contract: `../CONTRACT.md` "The template"). Skill: `figma-roblox-ui-import --board`.

**Request (the user, via the lead):** "Look at the entire plan and implement it into Studio 1. Make sure to import this frame
from Figma into Studio, make sure its scaled for all devices Mobile, Console, and PC …". This session's part: import the
Figma group as the template the screen / layout / range / specs sessions code against, with the contract's names.

**Status:** built and checked in the WIP place, Edit mode. **Not live** (the lead's swap moves `Final` into
`StarterGui.UI.WeaponsScreen`). The live `UI.WeaponsScreen` was not touched.

- **TREE.md**: every real path, the boxes the binder / layout need, and the 10 places it differs from the contract.
- **ASSETS.md**: picture → rbxassetid (38 uploads), with the ids for the range HUD.
- `tree.txt`: the full built tree with boxes, pictures and tints (also inside TREE.md).

## 1. The Figma node

Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → page InkShot → GROUP **FinalWeapons** `1639:2455` at (−7564, 13028), 1979 × 1080.
Board origin = `Base Color` `1639:2456` (1920 × 1080, 59 px right of the group's left edge: the extra 59 px are the
PRIMARY splat group's rotated box). Bounds re-read after the export: unchanged.

Not imported: Roblox Topbar (Core UI) `1646:3305` (Roblox draws its own), the five hidden cards (`1646:2991 / 2980 / 3013
/ 3024 / 3035`), Card2's hidden "Name" copy `1664:3622`. Side's hidden **Buy** `1666:55` and **Message** `1666:56` and
TEST's hidden splat `1651:3568` are imported as `Visible = false` parts: the planner exports clones (made visible on its
TEMP page), so **the user's layers were not shown / hidden or otherwise edited**.

## 2. What was built

`StarterGui.UI.Drafts.WeaponsScreen_Import`: **Frame 16, ImageButton 15, ImageLabel 54, TextLabel 35** (120 parts), every
GuiObject AnchorPoint 0.5, 0.5 (0 exceptions). See TREE.md for the tree. In short:

```
WeaponsScreen_Import (ScreenGui, Enabled false; Scaler = the live WeaponsScreen's, byte for byte)
└─ Final (1,0,1,0; Version "Final")
   ├─ Background                Base Color + Pattern, one picture, ScaleType Crop
   └─ Board (16:9)              BackBtn · Gems · Coins · Grid · Title · Tabs · Stats · Stage · TestBtn · Side · ItemName · Kills
      Grid  > Fade (hidden), SplatsBehind > SplatTR/BR/BL, Card2, Card3, Card4, Card1
              Card > [Edge], Plate, Face, Shade, [Texture], Render, Tag > Label, [NameTag > Label], [Lock > Shade, Icon, Price, Coin]
      Tabs  > PrimaryTab [Splat, Texture], SecondaryTab, UtilityTab, AbilityTab   (each > Label)
      TestBtn > Splat (hidden), Texture, Label        Side > SkinsBtn, PassivesBtn, BuyBtn (hidden) > Coin, Label; Message (hidden)
      Stats > BorderSplat, PanelLeft, PanelRight, Stat1-6 > Ribbon, Label, Value
      Coins / Gems > Holder, PlusBtn, Amount, Icon      Kills > Panel, Caption, Count      BackBtn > Label
```

**Recolouring** (white silhouettes + `ImageColor3`, as the contract asks): the four tab shapes (ONE picture,
`121446566697404`: open #FFFFFF / closed #171513), every card Plate and Face (rarity colours; the face keeps its black
drop shadow, which tinting leaves black), Card1's Edge (white). Also white + tint (the importer's rule for one-colour art):
TEST, BACK (#FF3D5E), SKINS / PASSIVES (#171513), BUY (#49F365), the kills panel, the coin / gem bars (#0E0E0E at 0.1
transparency), the lock icon (#000000), every splat (white). Everything else keeps its Figma colours (gun renders,
shades, halftones, tags, name tag, stat panels, ribbons, coin, gem, "+" buttons).

**Card colours in the template** (Figma = the game's `ItemRarity`): Card1 Ink AK Common #4D4D4D / #E9E9E9, Card2 Burst
Rifle Uncommon #44BE5A / #01F511, Card3 Shotgun Rare #4467BE / #0192F5, Card4 Sniper Epic #7844BE / #BC01F5.

## 3. Scaling

`--board`: one centred 16:9 Board (UIAspectRatioConstraint, FitWithinMaxSize) holding every section in Scale; the
Background fills the whole screen behind it (Crop). The Scaler keeps outlines and one-line texts proportional. The
device layouts (console ×0.92, ultrawide edge pins, tablet / phone three columns) are wf-layout's `WeaponsFinalLayout`.
DeviceSafeInsets: on notched phones the Background stops at the safe area (as FinalSettings).

## 4. Pipeline (files in this folder)

1. `make_params.py` → `params.json`; `planner_tree*.js` (read-only tree), `planner_sheet*.js` (TEMP page + 2x sheet +
   stored plan; `compact_js.py` drops comments for pasting). Plan copy verified: `plan_hash.py` **MATCH** (9977 chars,
   hash 2288477482) → `plan_raw.lua`, `rects.txt`.
2. **Figma lock** `reference/admin_dashboard/build/.figma_lock` held 16:49–16:55; TEMP page `1675:38` deleted by its id
   (no other TEMP pages left), lock released.
3. `fix_plan.py` (+ `planlib.py`) → `plan_fixed.lua`: the contract's tree (every change listed in its docstring).
4. `prepare.py` (the skill's, every key in `no_merge`, on `plan_forprep.lua`) then `post_prepare.py`: Background
   composited on #2FDD78; faces whitened (tinted back: max 1.6 / 255); Card1's plate split into Plate + Edge (layered
   back: 0.0 / 255); the white splat S1 from the raw Map Voting splat (`c0c1118a`, an ALPHA mask); merges → **38 uploads**
   (`final/`, `pieces.json`, `plan.lua`). The four tab shapes were pixel-identical (diff 0.00), so one picture.
5. Uploads: `upload_image` from 127.0.0.1:8912, one test picture first, then batches of 6–7: all 38 ok (`uploads.json`,
   `assets.json`, ASSETS.md).
6. Build: Studio HttpService can't reach localhost today (CONTRACT rule 11), so `build.lua` (31,212 bytes, checksum
   1091303304) ran **inline** through `execute_luau`, with the plan text (9,429 bytes, checksum 115693155) and asset table
   (2,065 bytes, checksum 4137678532) checked inside Studio before building, and the Scaler source taken from the live
   `WeaponsScreen.Scaler` after checking it equals the builder's (4,123 bytes, 4277262801). The old draft of the same
   name was parked first (`Drafts.WeaponsScreen_Import_Loadout1015`, the 10-15 InkShot Loadout import).
7. Post-build (inline): FitLine labels lost their UITextSizeConstraint (35); `Screen` → `Final` (attr Version "Final");
   Background → Final (Crop, ZIndex 0), Board ZIndex 1; SplatBR ScaleType Crop (Figma FILL on 159 × 150); gui attrs
   Design "Final", Note; DisplayOrder 0 (= the live WeaponsScreen).

## 5. Checks

- **11 sizes** (the skill's probe, run inline with Screen → Final): iPhone SE 667×375, iPhone 15 safe 734×372, Android
  20:9 844×390, iPad 4:3 1024×768, iPad Air 1180×820, Console 720p, Steam Deck 1280×800, PC 1080p, 21:9 2560×1080,
  Ultrawide 3440×1440, 4K: **no section off screen, no new overlaps, Background fills the screen at every size, max
  section error vs Figma 0.00 px, 35 labels, none squeezed.** Design overlaps (already in Figma, boxes only): the PRIMARY
  splat's box over Card1's top-left corner, SplatTR's box over the ABILITY tab.
- **Every part** (inner check, done locally because Studio can't fetch plan.lua: `check/dump_1080.txt` +
  `check/compare_dump.py`): **120 of 120 parts found, worst 0.00 px, every picture the right asset, every rotation right,
  no extra parts.** The four card ImageButtons have no image of their own (by design).
- **Visual:** `screen_capture` timed out twice in the shared Studio (the preview copy was destroyed straight away), so
  the layout was dumped from Studio at 1920 × 1080 (`check/draw_1080.txt`) and redrawn locally with the uploaded
  pictures and Studio's FredokaOne (`check/render_dump.py` → `check/studio_redraw.png`). **`compare.jpg`** = Figma (top)
  over the redraw (bottom): mean |diff| **3.97 / 255** outside Roblox's own top bar (grid 3.5, centre 3.1, stats 10.0:
  the redraw's text outlines). `check/compare_crops.jpg`: grid, centre, stats side by side.
- Loading: **not verified in Studio.** `ContentProvider:PreloadAsync` on the 38 fresh ids never returned (it ran in a
  spawned thread and was abandoned), and an enabled, unsaved copy showed no picture `IsLoaded` after 20 s. A control
  with 4 pictures the live game already uses (e.g. `83885031830243` from the live WeaponsScreen) did not load either
  (12 s), so Studio's content loading in Edit was stalled for everything at the time, not these uploads. The ids are the
  ones `upload_image` returned; the first playtest / Edit capture will show a stuck one (fix in the skill's gotchas:
  re-upload with one pixel's alpha nudged).

## 6. Not done / to know

- Not live, no binder (wf-screen), no layouts (wf-layout), no specs (wf-specs), no swap (lead).
- The Stage and card Renders are the Figma pictures (Ink AK / Burst Rifle / Shotgun / Sniper renders); the binder puts
  LoadoutStage's ViewportFrame / the item's own gun there.
- `Grid.Fade` is hidden (TREE.md §1); `Grid` does not clip.
- The SKINS view and the PASSIVES pop-up are not in Figma (PLAN D11): nothing to import for them.
- A first look in a real Edit capture / playtest is still owed (captures timed out here).
