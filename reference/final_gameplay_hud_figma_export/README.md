# FinalGameplayHUD import (Figma 1059:1884) — 2026-10-21

> "1. Import from figma into Roblox Studio 2. Make sure everything is under the WIP Place owned by Night X Liam" (Liam,
> 2026-10-21, with every FinalGameplayHUD plan pick D1-D30 chosen). This is the **import** piece of the build
> (`../final_gameplay_hud/build/CONTRACT.md`); the lead builds the runtime template from it.

**Where:** `StarterGui.UI.Drafts.FinalGameplayHUDScreen_Import` in the WIP place (116196356143708, group
NightKillerYT X LiamBorn), `Enabled = false`, not live and not read by any script. The live `UI.GameplayHUDScreen` was not
touched.

**Node:** Splatoon UI `6bTQxv11dp3IMSu63qjgwm` › InkShot › group **FinalGameplayHUD** `1059:1884` (1920 × 1080 at 4610,
5580; re-read after the build: unchanged, 8 layers) plus three page-level overlays that belong to the design but sit outside
the group: `Group 492` 1189:497 and `Group 493` 1189:519 (the two Points splats beside the clock) and `Announcement`
1213:823 (the orange goo plate + line under the top 10). HUD-style screen: no `--board`, every section keeps its own aspect
lock at its design spot.

## The tree (10 sections, 250 parts: CanvasGroup 2, Frame 77, ImageLabel 94, TextLabel 77; every anchor 0.5, 0.5)

- `Minimap` — `Outline` (native circle + hard drop shadow; the map itself is the live InkMinimap), `MapPlate` (the "M MAP"
  plate: `Panel`, `Gloss`, `Key` > `Cap` (circle) + `Letter` "M", `Label` "MAP").
- `Timer` — `Panel` (slanted, 10 px corners), `Clock` "01:51" (centred), `Mode` "TDM", `ModeIcon`.
- `TagCounter` — `Panel`, `Gloss`, `Icon` (target icon with its drop shadow), `Kills` "19", `Streak` "2 Streak".
- `Top10` — `Card1`…`Card7` as drawn (each `Splat` > `RimEdge`, `Rim`, `Body`, `Well`; `Avatar`; `Kills`; `Rank` from Card2
  on) and `Trophy` (one picture, shadow baked in). Card1 is the big 1st card.
- `CoinFeed` — `Unit` (the big line: `Plate` > `Drop1`-`Drop5`, `Outline`, `Body`, `Bar`, `Waves`, `BarLine`, `Gloss`;
  `Coin`, `Amount` "915", `Reason` "Tagged Eva!"), `Bonus1`-`Bonus3` and `Hist1`-`Hist2` (CanvasGroups at 42 % / 22 %), each
  `Coin`, `Amount`, `Reason`.
- `KillFeed` — `Kill1`…`Kill4` (`Strip`, `Gloss`, `Attacker`, `Arrow`, `Victim`; names in Nunito ExtraBold as drawn — the
  game keeps FredokaOne, D2).
- `Currency` — `Panel`, `Gloss`, `CoinBack`, `Coin`, `Amount` "100,460".
- `PointsL` / `PointsR` — `RimEdge`, `Rim`, `Body`, `Score` "75", `Label` "Points" (both turned ±7° as drawn), `Drop1`-`Drop4`.
- `Announcement` — `Plate` (as in the coin line, stretched as drawn) and `Line` "LIAMBORN IS ON A 5 KILL STREAK".

Texts with a drop shadow are Frames holding `Shadow` + `Text` labels (the shape the HUD code reads). Names follow the
contract, so the template binds the same words.

**Left out on purpose:** the mock background, the version line, the crosshair, the key hints and the weapon slots (all kept
as live, PLAN §10/§12), and the mock map content. The wrappers `Group 505` (around the five top/bottom parts), `Group 518`
(around Currency) and `Group 521` (around the big coin line) were skipped and their children moved up.

**Recolouring:** native parts (circles, wells, gradients, strokes, texts) recolour in Studio. One-colour pictures are white +
ImageColor3 (`Outline`, `BarLine`, `CoinBack`, `Arrow`). The splats and the goo plate are baked colour here; the runtime
template uses the template art below (InkTint splats, white 9-slice panels).

## Template art (for the lead's template; `../final_gameplay_hud/build/import/assets.json` has every field)

Made from clones on the skill's TEMP page (the design itself untouched), exported at 2x (the goo plate 2.5x, the arrow 4x),
transparent: the TEMP page background is 0 % opaque, so no canvas grey (30,30,30) is baked in and nothing needed keying
(make_art.py checks it). Scripts and proofs: `../final_gameplay_hud/build/import/art/` (`make_art.py`, `verify_art.py`,
`check/nineslice.png`, `check/*_vs_*.png`).

- **9-slice panels** (Timer, Tag Counter, Currency, the kill strip, the M MAP plate; 10 px vertex corners read from
  `vectorNetwork`): `<Name>Panel` = white opaque fill + the 1 px black edge baked in (black stays black under any tint),
  `<Name>Fill` = the shape without the edge (glows, shines, gold rows), `<Name>Gloss` = the top gloss at full strength (Figma
  draws it at 10 %: ImageTransparency 0.9). Figma's Timer has no gloss; `TimerGloss` is made the same way to match. The
  SliceCenter comes from the pixels: the fixed columns hold the slanted, rounded ends and the middle row is only 2 px, so
  **SliceScale = AbsoluteSize.Y / PNG height** keeps the ends at the design aspect while only the middle stretches sideways.
  Proof: each panel tinted #08080B at its Figma opacity matches the import's own Figma render to 0.3-1.2/255 on average.
- **InkTint** (D25; the Trythis method): `<Name>_tint` (grey shading; ImageColor3 = the team ink, as Trythis paints it with
  `store:TeamColor`) under `<Name>_gloss` (white highlights, never tinted), same box. Split inks (max channel 255): PointsSplatL [172, 255, 1], PointsSplatR [255, 46, 228], PointsDrop [160, 255, 21], CardSplat [172, 255, 4].
  A lime split painted pink against Figma's own pink piece: PointsDrop 16.2/255 (vs PointsDropR), CardSplat 14.5/255 (vs CardSplatPink) (the Trythis cards were 12.9/255).
- **Goo plate** (`Group 516` of the coin line without droplets, coin or text): 9-slice with the splashy ends fixed and the
  bar (columns 250-650 of 872 px = 100-260 design px) stretching; it serves the coin line, lane A and lane B. Droplets
  `GooDrop1`-`5` are separate.
- **Kill feed extras** asked by the feed piece: `KillStrip` / `KillStripFill` (Kill 3's 30.72 px strip, 12.48 px slant),
  `KillStripGlow` (the fill blurred like the preview's `drop-shadow(0 0 6px)`, 9 px margin), `KillArrow` (white »). Kill 3's
  gloss sits at (1.16, 0.28) inside its strip in Figma.

| Name | Asset id | PNG (px per design px) | SliceCenter | Look | Purpose |
|---|---|---|---|---|---|
| TimerPanel | 125086704416564 | 512x252 @2x | Rect(59, 125, 451, 127) | ImageColor3 #08080B, ImageTransparency 0.06 | Timer.Panel: the clock's dark slanted panel (both ends slanted), 10 px vertex corners |
| TimerFill | 138375501253354 | 510x250 @2x | Rect(58, 124, 450, 126) | ImageColor3 #08080B, ImageTransparency 0.06 | Timer panel shape without the edge: the last-10 s red edge glow / shine mask |
| TimerGloss | 130643319512927 | 510x250 @2x | Rect(23, 124, 486, 126) | ImageColor3 #FFFFFF, ImageTransparency 0.9 | Timer gloss (made to match the other panels; Figma's Timer has none): 10 % top gloss |
| TagPanel | 125425831729201 | 370x118 @2x | Rect(24, 58, 308, 60) | ImageColor3 #08080B, ImageTransparency 0.06 | TagCounter.Panel: kills + streak panel (right end slanted) |
| TagFill | 113301737598046 | 368x116 @2x | Rect(23, 57, 307, 59) | ImageColor3 #08080B, ImageTransparency 0.06 | TagCounter panel shape without the edge: the streak milestone shine band |
| TagGloss | 112840860575678 | 376x114 @2x | Rect(4, 56, 345, 58) | ImageColor3 #FFFFFF, ImageTransparency 0.9 | TagCounter.Gloss (Figma 1189:770) |
| CurrencyPanel | 109031366073916 | 466x108 @2x | Rect(24, 53, 405, 55) | ImageColor3 #08080B, ImageTransparency 0.06 | Currency.Panel: the coin balance pill (right end slanted) |
| CurrencyFill | 107188296965533 | 464x106 @2x | Rect(23, 52, 404, 54) | ImageColor3 #08080B, ImageTransparency 0.06 | Currency panel shape without the edge: the arrival shine band |
| CurrencyGloss | 97491832053878 | 456x104 @2x | Rect(4, 51, 422, 53) | ImageColor3 #FFFFFF, ImageTransparency 0.9 | Currency.Gloss (Figma 1193:782) |
| KillStrip | 119077722066296 | 538x68 @2x | Rect(32, 33, 503, 35) | ImageColor3 #08080B, ImageTransparency 0.12 | KillFeed row strip (Kill 3, 30.72 px tall, 12.48 px slant), black 1 px edge baked in |
| KillStripFill | 73194968965359 | 536x66 @2x | Rect(31, 32, 502, 34) | ImageColor3 #08080B, ImageTransparency 0.12 | KillFeed strip without the edge: 10 % gloss / shine band / gold + red row fills |
| KillStripGloss | 128709834806974 | 532x62 @2x | Rect(30, 30, 508, 32) | ImageColor3 #FFFFFF, ImageTransparency 0.9 | KillFeed strip gloss (Figma Kill 3 Gloss 1189:549) |
| MapPanel | 133291293617269 | 296x108 @2x | Rect(37, 53, 247, 55) | ImageColor3 #08080B, ImageTransparency 0.06 | MapPlate.Panel: the M MAP plate under the round map |
| MapFill | 91947002480789 | 294x106 @2x | Rect(36, 52, 246, 54) | ImageColor3 #08080B, ImageTransparency 0.06 | MapPlate panel shape without the edge |
| MapGloss | 110642973036276 | 292x104 @2x | Rect(37, 51, 268, 53) | ImageColor3 #FFFFFF, ImageTransparency 0.9 | MapPlate.Gloss (Figma 1193:794) |
| KillStripGlow | 130899775950719 | 572x102 @2x | Rect(55, 50, 516, 52) | ImageColor3 #FFC83C, ImageTransparency 0.3 | KillFeed gold-row glow: the strip blurred like drop-shadow(0 0 6px), 9 px margin all round |
| PointsSplatL_tint | 100040712715926 | 416x308 @2x | - | team ink (InkTint) | PointsL.Splat: the left Points splat (RimEdge + Rim + Body), grey shading; ImageColor3 = team ink |
| PointsSplatL_gloss | 77780978327453 | 416x308 @2x | - | as is | PointsL.Gloss: its white highlights, drawn on top of the tint, never tinted |
| PointsSplatR_tint | 72588763824516 | 416x308 @2x | - | team ink (InkTint) | PointsR.Splat: the right Points splat (its own shape), grey shading; ImageColor3 = team ink |
| PointsSplatR_gloss | 88481005281812 | 416x308 @2x | - | as is | PointsR.Gloss: its white highlights |
| PointsDrop_tint | 128441838152212 | 56x54 @2x | - | team ink (InkTint) | PointsL/R.Drop1-4: the splat's droplet (draw the 15 px ones at 0.64 x), grey shading; team ink |
| PointsDrop_gloss | 128803987474462 | 56x54 @2x | - | as is | the droplet's white highlight |
| CardSplat_tint | 96231486063383 | 276x276 @2x | - | team ink (InkTint) | Top10 CardN.Splat: the player-card ink splat (1st card size; the rest at 0.887 x), grey shading; ImageColor3 = the player's team ink |
| CardSplat_gloss | 105910795754878 | 276x276 @2x | - | as is | Top10 CardN.Gloss: its white highlights |
| GooPlate | 74374829457671 | 872x208 @2.5x | Rect(250, 103, 650, 105) | ImageColor3 #FFFFFF | Announce LaneA/LaneB + CoinFeed Plate.Body: the orange goo plate alone (no droplets, coin or text), 9-slice: the splashy ends stay, the bar stretches |
| GooDrop1 | 82861791667539 | 55x48 @2.5x | - | as is | Plate.Drop1 (coin line Droplet 1) |
| GooDrop2 | 99192177124592 | 42x28 @2.5x | - | as is | Plate.Drop2 |
| GooDrop3 | 78665537462969 | 38x30 @2.5x | - | as is | Plate.Drop3 |
| GooDrop4 | 106375472555456 | 38x28 @2.5x | - | as is | Plate.Drop4 |
| GooDrop5 | 84958567114631 | 42x32 @2.5x | - | as is | Plate.Drop5 |
| KillArrow | 101934900068549 | 64x40 @4x | - | ImageColor3 #38D9FF | KillFeed >> arrow between the names (white; tint per row) |

Icons reused from the import as they are:

| Name | Asset id | PNG px | Purpose |
|---|---|---|---|
| Coin | 125777967907277 | 256x256 | the coin (Figma image 8739534e, 512 px source cut to 256 px); every CoinFeed / Currency Coin |
| Trophy | 72810883155034 | 84x88 | Top10.Trophy (with its hard drop shadow baked in) |
| TargetIcon | 118455499620034 | 150x154 | TagCounter.Icon: the target icon, 65 px, hard drop shadow baked in (D24: also the mode icon) |
| ModeIcon | 79349595390545 | 56x56 | Timer.ModeIcon: the same target icon at 23 px, no shadow |
| CoinBack | 87101936803049 | 118x110 | Currency.CoinBack: the dark circle behind the coin (white, tinted #08080B) |

## Pictures of the import (70 uploads for 94 picture parts)

| Picture | Asset id | PNG px | Used by |
|---|---|---|---|
| R1 | 111232166492996 | 296x108 | MapPlate/Panel |
| R2 | 86962764807053 | 292x104 | MapPlate/Gloss |
| R3 | 101142535338644 | 512x252 | Timer/Panel |
| R4 | 79349595390545 | 56x56 | Timer/ModeIcon |
| R5 | 107186294048895 | 370x118 | TagCounter/Panel |
| R6 | 132943344109731 | 376x114 | TagCounter/Gloss |
| R7 | 118455499620034 | 150x154 | TagCounter/Icon |
| R8 | 112439496497647 | 218x214 | Splat/RimEdge |
| R9 | 115866689403121 | 208x204 | Splat/Rim |
| R10 | 79799152341770 | 184x184 | Splat/Body |
| R11 | 76252964202359 | 89x89 | Card1/Avatar |
| R12 | 89827992609840 | 188x184 | Splat/RimEdge |
| R13 | 80599297378065 | 180x176 | Splat/Rim |
| R14 | 110246562893625 | 158x158 | Splat/Body |
| R15 | 99781320750760 | 77x77 | Card2/Avatar |
| R16 | 127823029203184 | 194x190 | Splat/RimEdge (x5) |
| R17 | 140515335191252 | 186x182 | Splat/Rim (x3) |
| R18 | 105525518751660 | 164x164 | Splat/Body (x3) |
| R19 | 93089585923541 | 79x79 | Card3/Avatar |
| R23 | 107767095918233 | 79x79 | Card4/Avatar |
| R25 | 73691068261138 | 186x182 | Splat/Rim (x2) |
| R26 | 85879504669567 | 164x164 | Splat/Body (x2) |
| R27 | 105683184242006 | 79x79 | Card5/Avatar |
| R31 | 73132210254561 | 79x79 | Card6/Avatar |
| R35 | 131773355668599 | 79x79 | Card7/Avatar |
| R36 | 72810883155034 | 84x88 | Top10/Trophy |
| R37 | 125777967907277 | 256x256 | Bonus1/Coin, Bonus2/Coin, Bonus3/Coin, Hist1/Coin, Hist2/Coin, Unit/Coin, Currency/Coin (x7) |
| R42 | 113330415586844 | 44x38 | Plate/Drop1 |
| R43 | 86915219233709 | 34x22 | Plate/Drop2 |
| R44 | 106663010780689 | 30x24 | Plate/Drop3 |
| R45 | 119997680469616 | 30x22 | Plate/Drop4 |
| R46 | 116939124183421 | 34x26 | Plate/Drop5 |
| R47 | 92460848961803 | 698x166 | Plate/Outline |
| R48 | 121746202169139 | 690x162 | Plate/Body |
| R49 | 139181567900765 | 598x114 | Plate/Bar |
| R50 | 99397823256171 | 568x28 | Plate/Waves |
| R51 | 98279109917809 | 578x70 | Plate/BarLine |
| R52 | 75956849257315 | 680x152 | Plate/Gloss |
| R54 | 89220869307698 | 536x66 | Kill1/Strip |
| R55 | 97844348022961 | 532x62 | Kill1/Gloss, Kill3/Gloss (x2) |
| R56 | 90770875768819 | 36x30 | Kill1/Arrow, Kill3/Arrow (x2) |
| R57 | 129824014927986 | 492x68 | Kill2/Strip |
| R58 | 112160631423544 | 486x62 | Kill2/Gloss |
| R59 | 88431299161255 | 36x32 | Kill2/Arrow, Kill4/Arrow (x2) |
| R60 | 117798836776470 | 538x68 | Kill3/Strip |
| R63 | 98968689562114 | 568x68 | Kill4/Strip |
| R64 | 116487622305914 | 562x62 | Kill4/Gloss |
| R66 | 114238258756473 | 466x108 | Currency/Panel |
| R67 | 107640497821661 | 456x104 | Currency/Gloss |
| R68 | 87101936803049 | 118x110 | Currency/CoinBack |
| R70 | 95051245663343 | 416x310 | PointsL/RimEdge, PointsR/RimEdge (x2) |
| R71 | 72923838108075 | 408x300 | PointsL/Rim |
| R72 | 99578584894331 | 360x272 | PointsL/Body |
| R73 | 115108495968405 | 38x38 | PointsL/Drop1, PointsL/Drop2, PointsL/Drop4 (x3) |
| R75 | 109703031882945 | 56x54 | PointsL/Drop3 |
| R78 | 124140556466077 | 408x300 | PointsR/Rim |
| R79 | 71731020331771 | 360x278 | PointsR/Body |
| R80 | 133502542710075 | 38x38 | PointsR/Drop1, PointsR/Drop2, PointsR/Drop4 (x3) |
| R82 | 97370143485192 | 56x54 | PointsR/Drop3 |
| R84 | 112020350461713 | 82x42 | Plate/Drop1 |
| R85 | 86691144463566 | 60x24 | Plate/Drop2 |
| R86 | 136815460527582 | 54x28 | Plate/Drop3 |
| R87 | 132367443156279 | 54x24 | Plate/Drop4 |
| R88 | 126619595020609 | 60x30 | Plate/Drop5 |
| R89 | 87975650912507 | 1024x140 | Plate/Outline |
| R90 | 80358880763799 | 1024x137 | Plate/Body |
| R91 | 115578643329154 | 1024x112 | Plate/Bar |
| R92 | 115656949580498 | 1024x30 | Plate/Waves |
| R93 | 81038634950102 | 1024x72 | Plate/BarLine |
| R94 | 118556381739876 | 1024x131 | Plate/Gloss |

## Pipeline (figma-roblox-ui-import skill)

1. `make_params.py` → `params.json` (186 renames, 9 keeps, 16 skips, 10 moves, 2 flattens, 3 page overlays as `extra`).
2. Tree check, then the sheet run: TEMP page `1232:2`, sheet `1232:3` (1907 × 993), stored plan `1232:235` (17010 chars,
   hash 3746224912); `plan_raw.lua` read back in two slices, `plan_hash.py` → MATCH.
3. `download_assets` of the sheet at 2x → `sheet.png` (3814 × 1986, 76 % transparent); the 11 raw images saved by SHA-1
   prefix in `raw/` (the coin 8739534e is the only FILL source used).
4. `fix_plan.py` → `plan_fixed.lua` (186 elements): Trophy and TagCounter.Icon folded into one picture each, the big coin
   line drawn under the bonus lines again (Figma order), growing labels widened (list in its docstring).
5. `prepare.py`: 94 pictures → 70 uploads; one loose merge (Kill3's gloss = Kill1's, mean diff 1.1, same shape).
6. Uploaded from `http://127.0.0.1:8894/final/` one or two at a time (batches of 3+ timed out while other sessions were busy
   in Studio). `uploads.json`, `assets.json`.
7. `gen_build.py FinalGameplayHUDScreen_Import "1059:1884 FinalGameplayHUD"` → `build.lua` 39797 bytes, checksum
   2797986084. Studio: `… built: CanvasGroup=2, Frame=77, ImageLabel=94, TextLabel=77 | anchors not 0.5,0.5: 0`.
8. Post-build: 77 FitLine UITextSizeConstraints removed; the 8 kill-feed names set to Nunito ExtraBold (+ Italic for the
   LiamBorn rows) as drawn.

## Checks

- `probe.lua` (11 sizes, iPhone SE … 4K): nothing off screen at any size, max section error vs Figma **0.00 px**, 45
  labels, none squeezed. Overlaps: none at 1080p and at 9 other sizes; at 4K it lists `Announcement/Drop1 x Top10/Shadow`.
  That is a 0.32 design-px touch, identical at 1080p and 4K (measured: Card1's `Kills.Shadow` box ends at y 284.32, Drop1's
  transparent 1 px top margin starts at 284.00): the Announcement plate sits exactly on the top 10's bottom edge in Figma,
  and the touch only passes the probe's 0.5 screen-px tolerance when doubled. No visible pixels overlap.
- `inner.lua`: 186 parts, 250 boxes, worst **0.25 px**, none over 0.5, nothing missing, every ImageLabel has an image.
  Only 4 boxes differ at all: the Points splats' text shadows, turned ±7°. Their (0, 2) px shadow offset turns with the text
  in Studio (as Figma draws it), and the check adds it unturned: 2·sin 7° = 0.24 px. Every other part is under 0.05 px.
- All 70 import ids and the 36 template-art + icon ids load in Studio (`ContentProvider` → `AssetFetchStatus.Success`).
- **Visual check:** Studio's Edit captures drew no GUI on 2026-10-21 (`StarterGui.ShowDevelopmentGui` is off; a copy in
  CoreGui didn't draw either), so the draft was laid out at 1920 × 1080 in Edit mode, every visible part dumped
  (`check/studio_dump.json`, POSTed to a localhost receiver) and redrawn with the uploaded pictures (`check/redraw.py`,
  Studio's bundled FredokaOne / Nunito fonts). `compare.jpg`: Figma with the page overlays above, the redraw below. They
  match part for part; the map circle is empty on purpose (the live minimap draws it).
- TEMP page deleted (its sheet and art frames with it); the group's bounds and the overlays re-read afterwards: unchanged.

## Not done here

- Not live and not wired: the lead builds `Drafts.GameplayHUDScreen_Final` from this and the template art (CONTRACT.md).
- The Top 10 is drawn with 7 cards; the template makes 10 from these (1st card size and the 120 px size).
- Text boxes keep Figma's sample words: longer runtime words (OVERTIME, long names) need the template's own layout.
- The coin line and Announcement plates here are the baked Figma pictures; the runtime plates use `GooPlate` (9-slice).
