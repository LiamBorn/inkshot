# inv2-import: the Pages template (notes for the lead and inv2-binder)

Status 2026-11-12 00:23Z: **BUILT and checked.** `StarterGui.UI.Drafts.InventoryScreen_Pages` (template: 198 nodes, all 104
§3 names / classes, card attributes filled, 0 anchors off, every ImageLabel has an image, 133 pictures preload with 0 failures)
and `StarterGui.UI.Drafts.InventoryScreen_PagesImport` (11 sizes: 0 new overlaps, 0.00 px, anchors 0; 254 parts worst 0.01 px).
Records: `reference/final_inventory_v2/build/import/README.md`, `tree.txt`, `compare.jpg`, `CHANGES.md`;
`reference/final_inventory_v2_figma_export/README.md`. `.studio_lock` released 00:22:40Z.

**Name trap:** `Templates.Card.Selected` collides with the ImageButton property `GuiObject.Selected`: `card.Selected` is the
boolean. Use `card:FindFirstChild("Selected")`.

**Decision (lead, 00:3xZ, CONTRACT §3 / §9):** the card's selected picture is renamed `Templates.Card.Selected` →
**`SelectedArt`** (child `SelPose` unchanged); the binder reads `FindFirstChild("SelectedArt") or FindFirstChild("Selected")`
meanwhile. **Done 00:54Z** (`rename_selected.lua`): the draft's card child is `SelectedArt` now; scan of both drafts: 0 property-shadowing
names, 0 duplicate sibling names; `template.lua` / `check_template.lua` already build / check `SelectedArt`.
## Names = CONTRACT §3, with these measured differences (Figma wins for the look; tell me if you want the contract's)

1. **Card Count splat = the Figma rect 62.76 x 61.53, Rotation -10.41** (the contract's 72 x 72 is that rect's rotated
   bounding box). `Count` is an 80 x 80 Frame centred on the plate corner + (2.88, 2.88); `Clip` = (0, 24, 80 x 32) in it;
   LabelA / LabelB = (0, 3.55, 80 x 24.9) in the Clip (TextScaled, box height = text size).
2. **Pager click splats = Figma 94.15 x 92.29, centred 4 px ABOVE the square's centre ((37.5, 34) in the 75 x 76 button),
   Roblox Rotation +14 on PrevBtn and -14 on NextBtn** (the contract had -14 / +14 and 108 x 108: Figma's -14 deg is
   +14 in Roblox; the preview's CSS rotate agrees: prev rotate(14deg), next rotate(-14deg)).
3. **Text boxes are the text size tall** (TextScaled + FitLine): ItemName (9, 182.65, 176.4 x 17.1), Subtitle
   (9, 200.4, 176.4 x 12.6) inside the 194.4 x 241.2 card (same centres as the contract's 18 / 13 px boxes).
4. **Pager Glyph** ("LB" / "RB", hidden) = a TextLabel 64 x 40, #3A3F4B, UICorner 12, 14 px outside its arrow, 18 px
   down (the preview's console bumpers): PrevBtn-local (-78, 18), NextBtn-local (89, 18).
5. **Popup.ArtView** = the Art box (253, 141, 147.84 x 144.96) + attributes `SkinBox` = Rect(-80, -2, 228, 104) and
   `TitleBox` = Rect(-70, 0, 218, 96) in ArtView px (the preview's skin 308 x 106 / title 288 x 96 boxes).
6. **Popup.Rarity** centred on the pop-up's content centre (board x 983.5, y 588.5): Popup-local (137.5, 245.9, 380 x 31.2).
7. **InspectBtn / EquipBtn** = clones of Final's ContentsBtn (Pose, Art = b159_white tinted, Texture, Splat at the left
   end, Label), at Popup x 113 / 336 (y 297.48), hidden. EquipBtn's Art + Splat #49F365.
8. **Open1-3** moved to the Figma's centred row (Popup x 167.5 / 266.5 / 365.5); ContentsBtn + List hidden.
9. **Wells / Band** both (360, 100, 1200 x 860) with attributes SlotOrigin (79.4, 48), SlotStep (211.68, 274.32); Band
   also Pitch 1200 and Fade (360, 470, 1450) [+1560].
10. **Templates** is a full-screen 16:9 Frame (like the Board), so `Templates.Card` / `Templates.Well` sizes are
    board-relative Scale; the Card sample = Legendary Koi (Body / Selected = the Legendary pictures, Item = CrateIcons.KoiCrate).

## Picture ids (uploaded 2026-11-11)

| Picture | Asset |
|---|---|
| Body_Common / Uncommon / Rare / Epic / Legendary | 138281118978481 / 85974871726522 / 133181840500495 / 125384781719541 / 104681376277833 |
| Sel_Common / Uncommon / Rare / Epic / Legendary | 112767452275961 / 123523757835475 / 114832671317945 / 72707169504241 / 86654568081276 |
| Well (white silhouette; ImageColor3 black, ImageTransparency 0.84) | 140570978454955 |
| Pager pill (white; #F4B4B4 at ImageTransparency 0.65) | 136011501296242 |
| every splat (shared Map Voting voter splat, ScaleType Crop) | 130896131250780 |
