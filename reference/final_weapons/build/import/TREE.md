# FinalWeapons template: the real tree (wf-import, 2026-11-04)

**Where:** `StarterGui.UI.Drafts.WeaponsScreen_Import` (ScreenGui, `Enabled = false`, not live). The 10-15 InkShot Loadout
draft that had this name is parked as `Drafts.WeaponsScreen_Import_Loadout1015` (renamed, nothing deleted).

**Every name in CONTRACT.md "The template" exists at the path the contract gives.** Differences are only in z order,
visibility and boxes; they are listed under "Differs from the contract" below.

```
WeaponsScreen_Import  ScreenGui  Enabled false · IgnoreGuiInset true · ScreenInsets DeviceSafeInsets · ZIndexBehavior Sibling
│                     ResetOnSpawn false · DisplayOrder 0 (= the live WeaponsScreen) · attrs DesignWidth 1920, DesignHeight 1080,
│                     Design "Final", Figma "1639:2455 FinalWeapons", Note
├─ Scaler             LocalScript: byte-identical to the live WeaponsScreen.Scaler (4123 bytes, checksum 4277262801)
└─ Final              Frame 1,0,1,0 (AnchorPoint 0.5,0.5, Position 0.5,0.5), attr Version "Final"
   ├─ Background      ImageLabel 1,0,1,0, ScaleType Crop, ZIndex 0: Base Color #2FDD78 + Pattern (one picture)
   └─ Board           Frame 1,0,1,0 + UIAspectRatioConstraint 16:9 (FitWithinMaxSize), ZIndex 1: the 1920 x 1080 board
      ├─ BackBtn · Gems · Coins · Grid · Title · Tabs · Stats · Stage · TestBtn · Side · ItemName · Kills   (build / z order)
```

How it scales: every part is in Scale of its parent and AnchorPoint 0.5, 0.5 (0 exceptions). The Board keeps 16:9 and
fits the screen (letterboxed by the Background on other shapes); there is **no UIScale on the Board** (the plan's §3
sketch had one): sizes come from the aspect-locked Board, and the Scaler rescales outlines (UIStroke `BaseThickness`) and
one-line texts (`FitLine`, past Roblox's 100 px cap). A layout that scales a section (console x0.92) can add its own
UIScale. Texts are FredokaOne, `TextScaled`, one line (`FitLine` attribute), at 1.155 x the Figma size.

## Differs from the contract (read these)

1. **`Grid.Fade` is `Visible = false`.** In Figma, Pattern Fade (Tabs) 1639:2463 is the group's lowest layer, under the
   opaque Base Color, so it draws nothing; your frame and the preview show the pattern behind the cards. It is in the
   tree (lowest Grid child) as a blurred green picture; set Visible to hide the pattern behind the grid.
2. **Card z order is Figma's: `Card2, Card3, Card4, Card1`** (ZIndex 3..6 in Grid; Fade 1, SplatsBehind 2). Card1 (the
   Selected look) draws last because its name tag hangs over Card4. Inside Card1: Edge, Plate, Face, Shade, Texture,
   Render, Tag, NameTag (NameTag over the gun picture). Inside Card3 / Card4: Plate, Face, Shade, Render, Tag, Lock.
3. **`Tabs.PrimaryTab.Splat` is PrimaryTab's lowest child**, not a sibling under the tabs: a Roblox child always draws
   over its parent's own picture, so the splat draws over the white tab shape (white on white: looks as in Figma) and
   under Texture and Label. Show it only on a white (open) tab; it is 110 x 110, Rotation -5.16, centred 21.4 px left of
   the tab's left edge and at the tab's mid-height (tab-local centre -20.35, 24.65). Same for `TestBtn.Splat` (hidden,
   194 x 194, Rotation -5.16).
4. **Button boxes include a 1 px transparent margin** around the Figma shape (the picture's antialiasing margin): tabs
   146 x 48 (shape 144 x 46), TestBtn 256 x 83 (254 x 81), BackBtn 268 x 86 (265.3 x 83.5), SkinsBtn / PassivesBtn
   174 x 44 (172 x 42), BuyBtn 174 x 94 (172 x 92), PlusBtn 37 x 37 (34.7). Every ImageButton IS its shape picture
   (no child "Panel"); recolour with `ImageColor3`.
5. **Coins / Gems children are in Figma's z order: Holder, PlusBtn, Amount, Icon** (the icon over the bar's left end).
6. **`Lock.Price` lost Figma's 1 px drop shadow** (it sits under the 1.5 px black outline) so Price stays one TextLabel.
7. **Grid's box is the preview's grid view** `BOARD.gridClip` (40, 268, 640 x 690), not a Figma layer; ClipsDescendants
   is false, so nothing is cut (the corner splats reach past it: SplatTR to x 733, SplatBL from x 6). Clip / scroll it
   in the binder if you need to. **Tabs' box** = the four tab shapes (72, 217, 627 x 47).
8. **Stat Values are centred on Figma's text boxes** (x = 1476.3 / 1476.3 / 1505.3 / 1760.5 / 1760.3 / 1760.3 board px),
   about 2 px right of the preview's `rows` value x (the preview measured a slightly wider box). Labels are centred on
   their ribbons, Rotation -2.5, outline #3A0A14 2 px.
9. **The name tag is ScaleType Stretch** (the preview stretches it plainly for long names: `preserveAspectRatio="none"`),
   not a 9-slice.
10. The Scaler sits on the ScreenGui (not inside Final); the live WeaponsScreen already has the identical one.

## Boxes for the binder and layout (board px at 1920 x 1080: left, top, width x height)

Cards (the button box = the plate; Card1 = the Selected look, 200 x 217 at slot (72, 287) + (-11, 0)):

| Card | Box | Plate tint | Face tint | Render | Tag text |
|---|---|---|---|---|---|
| Card1 (Ink AK, Common, Selected) | 61, 287, 200 x 217 | #4D4D4D | #E9E9E9 | Ink AK | Lvl: 40 |
| Card2 (Ink Burst Rifle, Uncommon) | 272, 287, 175 x 198 | #44BE5A | #01F511 | Burst Rifle | Lvl: 8 |
| Card3 (Ink Shotgun, Rare, locked 2,000) | 478, 290, 175 x 198 | #4467BE | #0192F5 | Shotgun | Lvl: 1 |
| Card4 (Ink Sniper, Epic, locked 3,000) | 72, 509, 175 x 198 | #7844BE | #BC01F5 | Sniper | Lvl: 1 |

Card children relative to the card's top-left (picture boxes include their 1 px margin and shadows):

| Part | REST (Card2) | SEL (Card1) |
|---|---|---|
| Edge | — | -4, -4, 208 x 225 (E1: the 3 px outline around the plate) |
| Plate | -1, -1, 177 x 200 (R9) | -1, -1, 202 x 219 (R30) |
| Face (+ shadow) | -4.4, -2.6, 184 x 208 (R10) | -4, -2.4, 209 x 226 (R31) |
| Shade | 1.6, 1.4, 172 x 196 (R11) | 2, 1.6, 197 x 214 (R32) |
| Texture | — | 2, 1.6, 197 x 214 (R33) |
| Render | 2, 19, 170 x 160 | 3, 17, 194 x 183 |
| Tag (+ shadow) | 5.1, 7, 106 x 44 (R13) → Label 2.2, 6.1, 101.4 x 23.1 | 7, 8, 119 x 46 (R36) → Label 1.8, 7.5, 115.3 x 23.1 |
| NameTag | — | 46.8, 173.6, 193 x 98 (R34) → Label 27.4, 47.6, 137.6 x 32.3 (#151515) |
| Lock (Card3/4) | 0, 0, 175 x 198 → Shade -1, -1, 177 x 200; Icon 52.3, 52, 74 x 74; Price 63.2, 104.6, 83.5 x 34.7; Coin 32.5, 107, 30 x 30 | — |

Other parts: Title 51, 145.4, 683 x 58.8 (left-aligned, 50.9 px Figma) · ItemName 817, 60.1, 448 x 86.6 (centred) ·
Kills 916, 150, 250 x 50 (Caption left-aligned at 947, Count centred at 1108) · Stage 791, 327, 500 x 472 · TestBtn
907, 842.8, 256 x 83 · Side 1178, 838, 172 x 92 (Message below it at 1158, 937.6, 212 x 23.1) · Stats 1366, 667,
498.2 x 386 (BorderSplat centred 1846, 668, 104, Rotation 40) · Coins 1414, 31, 218 x 49.6 · Gems 1640, 24, 224 x 61
· BackBtn 16.05, 968.95, 268 x 86 · Splats: SplatTR centre 668.05, 298.05 (110, Rotation -12), SplatBR 250, 702.95
(159 x 150, Rotation -10, ScaleType Crop), SplatBL 88, 687 (130, Rotation 18).

## Every part (generated from plan_fixed.lua: `tree.txt`)

Box = left, top, width x height at 1920 x 1080; img = picture key = asset id (ASSETS.md); tint = ImageColor3.

```
Final  Frame (Size 1,0,1,0)
  Background (below) / Board  (1920 x 1080, aspect-locked, centred)
  Background ImageLabel  [0.0, 0.0, 1920.0 x 1080.0]  img R1=120979242709085
    BackBtn ImageButton  [16.1, 969.0, 268.0 x 86.0]  img R2=96796258744524  tint #FF3D5E
      Label TextLabel  [50.0, 989.1, 200.0 x 46.2]  "BACK" centred 46.2 px white
    Gems Frame  [1640.0, 24.0, 224.0 x 61.0]
      Holder ImageLabel  [1669.7, 32.1, 196.0 x 46.0]  img R3=138792083254063  tint #0E0E0E  ImageTransparency 0.1
      PlusBtn ImageButton  [1822.2, 35.9, 37.0 x 37.0]  img R4=116332390440745
      Amount TextLabel  [1700.2, 36.8, 111.1 x 34.7]  "999,999" centred 34.7 px white
      Icon ImageLabel  [1645.6, 29.6, 49.8 x 49.8]  img R5=136366662359174  Rotation 15
    Coins Frame  [1414.0, 31.0, 218.0 x 49.6]
      Holder ImageLabel  [1438.6, 33.3, 195.0 x 45.0]  img R6=84243658160584  tint #0E0E0E  ImageTransparency 0.1
      PlusBtn ImageButton  [1592.3, 37.2, 37.0 x 37.0]  img R7=82682576322240
      Amount TextLabel  [1457.7, 38.3, 133.2 x 34.7]  "999,999" centred 34.7 px white
      Icon ImageLabel  [1414.0, 31.0, 49.6 x 49.6]  img R8=93848657319439
    Grid Frame  [40.0, 268.0, 640.0 x 690.0]
      Fade ImageLabel  [20.0, 246.0, 673.0 x 721.0]  img R37=91156707673221  Visible = false
      SplatsBehind Frame  [6.1, 232.8, 727.1 x 557.9]
        SplatTR ImageLabel  [613.0, 243.1, 110.0 x 110.0]  img S1=97457283276672  tint #FFFFFF  Rotation -12
        SplatBR ImageLabel  [170.5, 628.0, 159.0 x 150.0]  img S1=97457283276672  tint #FFFFFF  Rotation -10
        SplatBL ImageLabel  [23.0, 622.0, 130.0 x 130.0]  img S1=97457283276672  tint #FFFFFF  Rotation 18
      Card2 ImageButton  [272.0, 287.0, 175.0 x 198.0]
        Plate ImageLabel  [271.0, 286.0, 177.0 x 200.0]  img R9=125907708918460  tint #44BE5A
        Face ImageLabel  [267.6, 284.4, 184.0 x 208.0]  img R10=107204324594804  tint #01F511
        Shade ImageLabel  [273.6, 288.4, 172.0 x 196.0]  img R11=71274398034856
        Render ImageLabel  [274.0, 306.0, 170.0 x 160.0]  img R12=105539207557819
        Tag ImageLabel  [277.1, 294.0, 106.0 x 44.0]  img R13=122833199991721
          Label TextLabel  [279.3, 300.1, 101.4 x 23.1]  "Lvl: 8" centred 23.1 px white
      Card3 ImageButton  [478.0, 290.0, 175.0 x 198.0]
        Plate ImageLabel  [477.0, 289.0, 177.0 x 200.0]  img R9=125907708918460  tint #4467BE
        Face ImageLabel  [473.6, 287.4, 184.0 x 208.0]  img R10=107204324594804  tint #0192F5
        Shade ImageLabel  [479.6, 291.4, 172.0 x 196.0]  img R11=71274398034856
        Render ImageLabel  [481.0, 308.0, 170.0 x 160.0]  img R17=75983978888979
        Tag ImageLabel  [483.1, 297.0, 106.0 x 44.0]  img R13=122833199991721
          Label TextLabel  [485.3, 303.1, 101.4 x 23.1]  "Lvl: 1" centred 23.1 px white
        Lock Frame  [478.0, 290.0, 175.0 x 198.0]
          Shade ImageLabel  [477.0, 289.0, 177.0 x 200.0]  img R19=108555977843229
          Icon ImageLabel  [530.3, 342.0, 74.0 x 74.0]  img R20=124132077823693  tint #000000
          Price TextLabel  [541.2, 394.6, 83.5 x 34.7]  "2,000" centred 34.7 px white outline #000000 1.5
          Coin ImageLabel  [510.5, 397.0, 30.0 x 30.0]  img R8=93848657319439
      Card4 ImageButton  [72.0, 509.0, 175.0 x 198.0]
        Plate ImageLabel  [71.0, 508.0, 177.0 x 200.0]  img R9=125907708918460  tint #7844BE
        Face ImageLabel  [67.6, 506.4, 184.0 x 208.0]  img R10=107204324594804  tint #BC01F5
        Shade ImageLabel  [73.6, 510.4, 172.0 x 196.0]  img R11=71274398034856
        Render ImageLabel  [75.0, 527.0, 170.0 x 160.0]  img R25=72230535839692
        Tag ImageLabel  [77.2, 516.0, 106.0 x 44.0]  img R13=122833199991721
          Label TextLabel  [79.4, 522.1, 101.4 x 23.1]  "Lvl: 1" centred 23.1 px white
        Lock Frame  [72.0, 509.0, 175.0 x 198.0]
          Shade ImageLabel  [71.0, 508.0, 177.0 x 200.0]  img R19=108555977843229
          Icon ImageLabel  [124.3, 561.0, 74.0 x 74.0]  img R20=124132077823693  tint #000000
          Price TextLabel  [135.2, 613.6, 83.5 x 34.7]  "3,000" centred 34.7 px white outline #000000 1.5
          Coin ImageLabel  [104.5, 616.0, 30.0 x 30.0]  img R8=93848657319439
      Card1 ImageButton  [61.0, 287.0, 200.0 x 217.0]
        Edge ImageLabel  [57.0, 282.9, 208.0 x 225.0]  img E1=118739656428642  tint #FFFFFF
        Plate ImageLabel  [60.0, 285.9, 202.0 x 219.0]  img R30=117032464626545  tint #4D4D4D
        Face ImageLabel  [57.0, 284.6, 209.0 x 226.0]  img R31=117758433420823  tint #E9E9E9
        Shade ImageLabel  [63.0, 288.6, 197.0 x 214.0]  img R32=74394195069788
        Texture ImageLabel  [63.0, 288.6, 197.0 x 214.0]  img R33=81665747212310
        Render ImageLabel  [64.0, 303.9, 194.0 x 183.0]  img R35=137878273142925
        Tag ImageLabel  [68.0, 294.9, 119.0 x 46.0]  img R36=84883714270383
          Label TextLabel  [69.8, 302.4, 115.3 x 23.1]  "Lvl: 40" centred 23.1 px white
        NameTag ImageLabel  [107.8, 460.6, 193.0 x 98.0]  img R34=130442682214352
          Label TextLabel  [135.2, 508.2, 137.6 x 32.3]  "Ink AK" centred 32.3 px colour #151515
    Title TextLabel  [51.0, 145.4, 683.0 x 58.8]  "CUSTOMIZATION" left 58.8 px white
    Tabs Frame  [72.0, 217.0, 627.0 x 47.0]
      PrimaryTab ImageButton  [71.0, 217.0, 146.0 x 48.0]  img R38=121446566697404  tint #FFFFFF
        Splat ImageLabel  [-4.4, 186.6, 110.0 x 110.0]  img S1=97457283276672  tint #FFFFFF  Rotation -5.16
        Texture ImageLabel  [71.0, 217.0, 146.0 x 48.0]  img R39=102082662626317
        Label TextLabel  [78.7, 228.9, 130.0 x 23.1]  "PRIMARY" centred 23.1 px colour #000000
      SecondaryTab ImageButton  [232.0, 216.0, 146.0 x 48.0]  img R38=121446566697404  tint #171513
        Label TextLabel  [239.7, 227.9, 130.0 x 23.1]  "SECONDARY" centred 23.1 px white
      UtilityTab ImageButton  [393.0, 217.0, 146.0 x 48.0]  img R38=121446566697404  tint #171513
        Label TextLabel  [400.7, 228.9, 130.0 x 23.1]  "UTILITY" centred 23.1 px white
      AbilityTab ImageButton  [554.0, 217.0, 146.0 x 48.0]  img R38=121446566697404  tint #171513
        Label TextLabel  [561.7, 228.9, 130.0 x 23.1]  "ABILITY" centred 23.1 px white
    Stats Frame  [1366.0, 667.0, 498.2 x 386.0]
      BorderSplat ImageLabel  [1794.0, 616.0, 104.0 x 104.0]  img S1=97457283276672  tint #FFFFFF  Rotation 40
      PanelLeft ImageLabel  [1351.6, 663.2, 307.0 x 412.0]  img R51=135774244062691
      PanelRight ImageLabel  [1619.7, 660.2, 259.0 x 400.0]  img R52=100954523936453
      Stat1 Frame  [1378.2, 682.0, 197.0 x 111.0]
        Ribbon ImageLabel  [1371.0, 738.6, 212.0 x 65.0]  img R53=73818547078542
        Label TextLabel  [1386.2, 759.7, 180.0 x 17.3]  Rotation -2.5  "DAMAGE PER SECOND" centred 17.3 px white outline #3A0A14 2
        Value TextLabel  [1377.8, 683.3, 197.0 x 57.8]  "340" centred 57.8 px white
      Stat2 Frame  [1378.2, 799.0, 197.0 x 111.0]
        Ribbon ImageLabel  [1371.0, 855.6, 212.0 x 65.0]  img R53=73818547078542
        Label TextLabel  [1386.2, 876.8, 180.0 x 17.3]  Rotation -2.5  "DAMAGE" centred 17.3 px white outline #3A0A14 2
        Value TextLabel  [1377.7, 800.3, 197.0 x 57.8]  "34" centred 57.8 px white
      Stat3 Frame  [1407.2, 916.0, 197.0 x 111.0]
        Ribbon ImageLabel  [1400.0, 972.6, 212.0 x 65.0]  img R53=73818547078542
        Label TextLabel  [1415.7, 993.8, 180.0 x 17.3]  Rotation -2.5  "HEADSHOT DAMAGE" centred 17.3 px white outline #3A0A14 2
        Value TextLabel  [1406.8, 917.3, 197.0 x 57.8]  "60" centred 57.8 px white
      Stat4 Frame  [1662.2, 673.6, 197.0 x 109.3]
        Ribbon ImageLabel  [1655.0, 728.6, 212.0 x 65.0]  img R53=73818547078542
        Label TextLabel  [1670.1, 749.7, 180.0 x 17.3]  Rotation -2.5  "FIRE RATE · RPM" centred 17.3 px white outline #3A0A14 2
        Value TextLabel  [1662.0, 675.0, 197.0 x 57.8]  "600" centred 57.8 px white
      Stat5 Frame  [1662.2, 789.0, 197.0 x 111.0]
        Ribbon ImageLabel  [1655.0, 845.6, 212.0 x 65.0]  img R53=73818547078542
        Label TextLabel  [1670.2, 866.8, 180.0 x 17.3]  Rotation -2.5  "RANGE · STUDS" centred 17.3 px white outline #3A0A14 2
        Value TextLabel  [1661.8, 790.3, 197.0 x 57.8]  "64" centred 57.8 px white
      Stat6 Frame  [1662.2, 906.0, 197.0 x 111.0]
        Ribbon ImageLabel  [1655.0, 962.6, 212.0 x 65.0]  img R53=73818547078542
        Label TextLabel  [1670.7, 983.8, 180.0 x 17.3]  Rotation -2.5  "FIRE MODE" centred 17.3 px white outline #3A0A14 2
        Value TextLabel  [1661.8, 907.3, 197.0 x 57.8]  "AUTO" centred 57.8 px white
    Stage ImageLabel  [791.0, 327.0, 500.0 x 472.0]  img R43=129397845957238
    TestBtn ImageButton  [907.0, 842.8, 256.0 x 83.0]  img R44=139412055926197  tint #FFFFFF
      Splat ImageLabel  [773.2, 788.2, 194.0 x 194.0]  img S1=97457283276672  tint #FFFFFF  Rotation -5.16  Visible = false
      Texture ImageLabel  [907.0, 842.8, 256.0 x 83.0]  img R45=80301266297332
      Label TextLabel  [929.5, 859.1, 200.0 x 52.0]  "TEST" centred 52 px colour #000000
    Side Frame  [1178.0, 838.0, 172.0 x 92.0]
      SkinsBtn ImageButton  [1177.0, 837.0, 174.0 x 44.0]  img R46=114267192442823  tint #171513
        Label TextLabel  [1189.0, 847.6, 150.0 x 23.1]  "SKINS" centred 23.1 px white
      PassivesBtn ImageButton  [1177.0, 887.0, 174.0 x 44.0]  img R46=114267192442823  tint #171513
        Label TextLabel  [1189.0, 897.6, 150.0 x 23.1]  "PASSIVES" centred 23.1 px white
      BuyBtn ImageButton  [1177.0, 837.0, 174.0 x 94.0]  img R48=117908711789984  tint #49F365  Visible = false
        Coin ImageLabel  [1195.0, 864.0, 40.0 x 40.0]  img R8=93848657319439
        Label TextLabel  [1243.0, 863.0, 100.0 x 41.6]  "2,000" left 41.6 px white
      Message TextLabel  [1158.0, 937.6, 212.0 x 23.1]  "Not enough coins" centred 23.1 px white  Visible = false
    ItemName TextLabel  [817.0, 60.1, 448.0 x 86.6]  "INK AK" centred 86.6 px white
    Kills Frame  [916.0, 150.0, 250.0 x 50.0]
      Panel ImageLabel  [915.0, 149.0, 252.0 x 52.0]  img R50=72265759681345  tint #171513
      Caption TextLabel  [947.0, 163.4, 125.0 x 23.1]  "Total Kills:" left 23.1 px white
      Count TextLabel  [1066.8, 157.7, 82.5 x 34.7]  "196" centred 34.7 px white
```
