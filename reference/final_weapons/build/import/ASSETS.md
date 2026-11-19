# FinalWeapons import: pictures -> asset ids

2026-11-04, wf-import. 60 pictures in the plan -> **38 uploads** (duplicates merged: the four tab shapes are one picture,
the three rest-card plates / faces / shades / tags one each, the six ribbons one, every coin one, every splat one).
Every id was uploaded with `upload_image` from `final/<key>.png` (served on 127.0.0.1:8912). Pictures are 2x the board px
(capped at 1024). "white" = a white silhouette: set `ImageColor3` to colour it (the template already holds the Figma colour).

| Key | Asset id (`rbxassetid://…`) | Pixels | What | Used by (under Final.Board) |
|---|---|---|---|---|
| R1 | `120979242709085` | 1024 x 576 | Base Color #2FDD78 + Pattern, opaque; ScaleType Crop, fills the screen | Final.Background |
| R2 | `96796258744524` | 536 x 172 | BACK shape, white (tint #FF3D5E) | BackBtn |
| R3 | `138792083254063` | 392 x 92 | gem holder bar, white (tint #0E0E0E, ImageTransparency 0.1) | Gems.Holder |
| R4 | `116332390440745` | 74 x 74 | gem "+" button (blue, own colours) | Gems.PlusBtn |
| R5 | `136366662359174` | 100 x 100 | gem icon (rotated 15 in Studio) | Gems.Icon |
| R6 | `84243658160584` | 390 x 90 | coin holder bar, white (tint #0E0E0E, ImageTransparency 0.1) | Coins.Holder |
| R7 | `82682576322240` | 74 x 74 | coin "+" button (yellow, own colours) | Coins.PlusBtn |
| R8 | `93848657319439` | 256 x 256 | coin icon (also the lock / BUY coins) | Coins.Icon, Grid.Card3.Lock.Coin, Grid.Card4.Lock.Coin, Side.BuyBtn.Coin |
| R9 | `125907708918460` | 354 x 400 | rest card plate silhouette, white (tint = rarity plate colour) | Grid.Card2.Plate, Grid.Card3.Plate, Grid.Card4.Plate |
| R10 | `107204324594804` | 368 x 416 | rest card face silhouette, white + black drop shadow (tint = rarity face colour) | Grid.Card2.Face, Grid.Card3.Face, Grid.Card4.Face |
| R11 | `71274398034856` | 344 x 392 | rest card Shade (#151515 gradient, own colours) | Grid.Card2.Shade, Grid.Card3.Shade, Grid.Card4.Shade |
| R12 | `105539207557819` | 340 x 320 | Ink Burst Rifle render (Card2) | Grid.Card2.Render |
| R13 | `122833199991721` | 212 x 88 | dark Lvl tag (rest cards) | Grid.Card2.Tag, Grid.Card3.Tag, Grid.Card4.Tag |
| R17 | `75983978888979` | 340 x 320 | Ink Shotgun render (Card3) | Grid.Card3.Render |
| R19 | `108555977843229` | 354 x 400 | lock Shade (card-sized #151515 gradient) | Grid.Card3.Lock.Shade, Grid.Card4.Lock.Shade |
| R20 | `124132077823693` | 148 x 148 | lock icon, white (tint #000000) | Grid.Card3.Lock.Icon, Grid.Card4.Lock.Icon |
| R25 | `72230535839692` | 340 x 320 | Ink Sniper render (Card4) | Grid.Card4.Render |
| R30 | `117032464626545` | 404 x 438 | selected plate silhouette (fill only), white (tint #4D4D4D) | Grid.Card1.Plate |
| R31 | `117758433420823` | 418 x 452 | selected face silhouette, white + black drop shadow (tint #E9E9E9) | Grid.Card1.Face |
| R32 | `74394195069788` | 394 x 428 | selected Shade | Grid.Card1.Shade |
| R33 | `81665747212310` | 394 x 428 | selected card's white halftone (Card Texture 1655:54) | Grid.Card1.Texture |
| R34 | `130442682214352` | 386 x 196 | cyan name tag with its arrow (+ white stroke + shadow) | Grid.Card1.NameTag |
| R35 | `137878273142925` | 388 x 366 | Ink AK render (Card1) | Grid.Card1.Render |
| R36 | `84883714270383` | 238 x 92 | dark Lvl tag (selected size) | Grid.Card1.Tag |
| R37 | `91156707673221` | 956 x 1024 | Pattern Fade (Tabs): blurred green rect (hidden) | Grid.Fade |
| R38 | `121446566697404` | 292 x 96 | tab shape, white (ONE picture for all four tabs: tint #FFFFFF open / #171513 closed) | Tabs.AbilityTab, Tabs.PrimaryTab, Tabs.SecondaryTab, Tabs.UtilityTab |
| R39 | `102082662626317` | 292 x 96 | PRIMARY's dark halftone (Tab Texture 1655:59) | Tabs.PrimaryTab.Texture |
| R43 | `129397845957238` | 1000 x 944 | centre gun render (Ink AK) | Stage |
| R44 | `139412055926197` | 512 x 166 | TEST shape, white | TestBtn |
| R45 | `80301266297332` | 512 x 166 | TEST's dark halftone (Test Texture 1655:64) | TestBtn.Texture |
| R46 | `114267192442823` | 348 x 88 | SKINS / PASSIVES shape, white (tint #171513) | Side.PassivesBtn, Side.SkinsBtn |
| R48 | `117908711789984` | 348 x 188 | BUY shape, white (tint #49F365) | Side.BuyBtn |
| R50 | `72265759681345` | 504 x 104 | Total Kills panel, white (tint #171513) | Kills.Panel |
| R51 | `135774244062691` | 614 x 824 | stat Panel Left (#151515 + shadow, own colours) | Stats.PanelLeft |
| R52 | `100954523936453` | 518 x 800 | stat Panel Right (#151515 + shadow, own colours) | Stats.PanelRight |
| R53 | `73818547078542` | 424 x 130 | red stat ribbon (#EF4A6B, white stroke, shadow; own colours) | Stats.Stat1.Ribbon, Stats.Stat2.Ribbon, Stats.Stat3.Ribbon, Stats.Stat4.Ribbon, Stats.Stat5.Ribbon, Stats.Stat6.Ribbon |
| S1 | `97457283276672` | 512 x 512 | white Map Voting splat (raw c0c1118a), every splat on the screen | Grid.SplatsBehind.SplatBL, Grid.SplatsBehind.SplatBR, Grid.SplatsBehind.SplatTR, Stats.BorderSplat, Tabs.PrimaryTab.Splat, TestBtn.Splat |
| E1 | `118739656428642` | 416 x 450 | Card1 Edge: the selected plate's white 3 px outline (tint #FFFFFF) | Grid.Card1.Edge |

**For the range HUD (wf-range):** panels `135774244062691` (Panel Left) / `100954523936453` (Panel Right), ribbon
`73818547078542`, BACK shape `96796258744524` (white: tint #FF3D5E), name tag `130442682214352`, tab shape
`121446566697404` (white: tint #171513 / #FFFFFF), TEST shape `139412055926197` (white), side-button shape
`114267192442823` (white: tint #171513), BUY shape `117908711789984` (white: tint #49F365), kills panel
`72265759681345` (white: tint #171513), coin `93848657319439`, splat `97457283276672` (white).
