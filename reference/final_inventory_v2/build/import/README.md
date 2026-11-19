# inv2-import: the FinalInventory pages Figma import + runtime template (WIP, 2026-11-11)

Session inv2-import ("Inventory pages: Figma import + template") of the FinalInventory pages build (`../CONTRACT.md` §2 /
§3). The request: the user's "Build this plan within Studio under WIP place" for the plan `../../PLAN.md` (every ★ pick
plus the 11-11 rounds), then "Open up multiple chats/worktrees to speed up the process".

| Instance (WIP, both Enabled = false) | What |
|---|---|
| `StarterGui.UI.Drafts.InventoryScreen_PagesImport` | the Figma import of FInalInventory `1606:1144` (`figma-roblox-ui-import --board`), checked at 11 sizes. Record: `../../../final_inventory_v2_figma_export/README.md` |
| `StarterGui.UI.Drafts.InventoryScreen_Pages` | the runtime template: one ScreenGui holding the Frame `Pages` with the CONTRACT §3 tree (this file) |

Nothing live changed: the live `UI.InventoryScreen` (its `Final` look is the rollback), every script and every spec are
untouched. At the swap the lead moves `Pages` into `UI.InventoryScreen` and sets `Look = "Pages"`.

## 1. The template (`template.lua`)

`template.lua` builds the CONTRACT §3 tree in design px (the 1920 x 1080 board from the frame's Base Color corner),
converted to Scale, AnchorPoint 0.5, 0.5 on every GuiObject (0 off). It **clones the live `UI.InventoryScreen.Final` parts**
whose Figma is unchanged, with their uploaded pictures: Background + Pattern, Left / BackBtn, Right / Coins + Gems, the whole
Popup (Pose, Flash, Box, CloseBtn, Title, Art, Owned, Desc, List, ContentsBtn, Open1-3, Notice), Empty.ShopBtn, FlyLayer,
FocusRing. New: Wells, Band, Pager, Popup.ArtView / Rarity / InspectBtn / EquipBtn, the Empty frame, `Templates.Card` /
`Templates.Well`. It refuses to overwrite.

ScreenGui `InventoryScreen_Pages`, as the live `InventoryScreen`: Enabled false, DisplayOrder 0 (ScreenPolicy sets 42),
IgnoreGuiInset, ResetOnSpawn false, Sibling, DeviceSafeInsets, ClipToDeviceSafeArea, SafeAreaCompatibility
FullscreenExtension; attributes DesignWidth / DesignHeight / Figma / Version "InventoryPages" / Note. `Pages` carries Version
"InventoryPages", Figma "1606:1144 FInalInventory", DesignWidth 1920, DesignHeight 1080 and is hidden (the binder shows it).

The full tree with every box (parent design px), rotation, id and visibility: [`tree.txt`](tree.txt). In short:

```
Pages
  Background            Final's (#FF5C5C + Pattern Crop: the whole screen at any aspect)
  Board                 16:9, centred; ZIndex: Wells 1, Band 2, Pager 3, Left 4, Right 5, Popup 6, Empty 7, FlyLayer 8, FocusRing 9
    Wells, Band         (360, 100, 1200 x 860), empty: the binder clones Templates.Well / Card per slot; attrs SlotOrigin
                        (79.4, 48), SlotStep (211.68, 274.32); Band also Pitch 1200, Fade (360, 470, 1450) [+1560], no clip
    Pager               (785, 972, 350 x 76.16): PrevBtn { Pose, Splat (hidden), Box, Label ">" turned 180, Glyph "LB" (hidden) },
                        Count { Pill, Clip { LabelA "1/3", LabelB } }, NextBtn { ..., Glyph "RB" }; 35 % per part
    Left, Right         Final's BACK and coin / gem bars
    Popup (hidden)      Final's + ArtView (attrs SkinBox / TitleBox), Rarity (hidden), InspectBtn / EquipBtn (hidden, clones of
                        ContentsBtn recoloured); ContentsBtn + List hidden; Open1-3 on the Figma's centred row (x 167.5 / 266.5 / 365.5)
    Empty (hidden)      Sub "Open crates and play Missions to fill it" + ShopBtn (Final's); no title
    FlyLayer, FocusRing Final's
  Templates (hidden, 16:9)
    Card                ImageButton 194.4 x 241.2 at slot 1 (439.4, 148); attrs Body_<Rarity>, Sel_<Rarity>
      Pose, Body, SelectedArt { SelPose }, Shine, Item, ItemWide, ItemName, Subtitle, Count { Splat, Clip { LabelA, LabelB } }
    Well                the Empty Slot silhouette, black, ImageTransparency 0.84
```

### Differences from CONTRACT §3 (sent to the lead and inv2-binder, 00:2xZ)

1. **`Templates.Card.Selected` collided with the ImageButton property `GuiObject.Selected`** (`card.Selected` returns the
   boolean, not the picture). The lead's decision (00:3xZ, CONTRACT §3 / §9): rename it to **`SelectedArt`**.
   **Done 00:54Z:** the built draft renamed in place by `rename_selected.lua`; its scan of both drafts found 0 child names that
   shadow a parent property / method / event and 0 duplicate sibling names. `template.lua` builds `SelectedArt`.
2. **Count splat = the Figma rect 62.76 x 61.53, Rotation −10.41** (the contract's 72 x 72 is its rotated bounding box).
   `Count` is an 80 x 80 Frame centred on the plate corner + (2.88, 2.88); `Clip` (0, 24, 80 x 32); LabelA / LabelB
   (0, 3.55, 80 x 24.9).
3. **Pager click splats = Figma 94.15 x 92.29**, centred 4 px above the square's centre ((37.5, 34) in the 75 x 76 button),
   **Rotation +14 on PrevBtn and −14 on NextBtn** (Figma's −14° is +14 in Roblox; the preview's CSS agrees; the contract had
   the signs flipped and 108 x 108).
4. **Text boxes are the text size tall** (TextScaled + FitLine): ItemName (9, 182.65, 176.4 x 17.1), Subtitle (9, 200.4,
   176.4 x 12.6), same centres as the contract's 18 / 13 px boxes.
5. **Glyph** = a 64 x 40 TextLabel (#3A3F4B, UICorner 12, padding), the preview's console bumper spot: PrevBtn-local (−78, 18),
   NextBtn-local (89, 18).
6. **ArtView** = the Art box + attributes `SkinBox` Rect(−80, −2, 228, 104) and `TitleBox` Rect(−70, 0, 218, 96) (ArtView px:
   the preview's skin 308 x 106 and title 288 x 96 boxes). **Rarity** at Popup (137.5, 245.9, 380 x 31.2), #F58F01.
7. **Templates** is a full-screen 16:9 Frame like the Board, so `Card` / `Well` Scale sizes are board-relative (the binder
   re-boxes them in Band / Wells).

## 2. The pictures (asset ids)

New uploads (2026-11-11, `../../../final_inventory_v2_figma_export/uploads_new.json`):

| Picture | Asset | What |
|---|---|---|
| `Body_Common` / `Uncommon` / `Rare` / `Epic` / `Legendary` | 138281118978481 / 85974871726522 / 133181840500495 / 125384781719541 / 104681376277833 | the plan's 2x card bodies (`preview/art/inv/card_<Rarity>.png`, 480 x 580 = 240 x 290 at the plate's (−20, −20)); vs the Figma sheet's own crops: mean 0.9 / 255 |
| `Sel_Common` / `Uncommon` / `Rare` / `Epic` / `Legendary` | 112767452275961 / 123523757835475 / 114832671317945 / 72707169504241 / 86654568081276 | the Selected looks (`sel_<Rarity>.png`, same box) |
| Well | 140570978454955 | the Empty Slot silhouette, white, full alpha (a Kit clone of Empty Slot 1 exported at 2x, 389 x 483) |
| Pager pill | 136011501296242 | the Page Count pill, white (import R40, 189 x 79 with a 1 px margin) |

Reused: every splat = 130896131250780 (the shared Map Voting voter splat), Final's Pattern, BACK, coin / gem bars, Box, X,
Desc, the 159 / 75 button shapes + halftone textures, spinner, InkSplat Ink1 / Ink2, the Koi sample (CrateIcons.KoiCrate).

## 3. Checks

| Check | Template (`_Pages`) | Import (`_PagesImport`) |
|---|---|---|
| Build | staged 13,803 bytes, checksum 448506756 (verified in Studio), run, destroyed: `Frame=48, ImageButton=14, ImageLabel=50, TextLabel=45, UIAspectRatioConstraint=2, UICorner=19, UIPadding=2, UIScale=16, UIStroke=2`, 0 anchors off, 0 property-named children (Name / Parent / Size), 0 ImageLabels without image | staged in 2 parts, joined 40,691 bytes, checksum 1050195275: `CanvasGroup=1, Frame=40, ImageButton=32, ImageLabel=104, TextLabel=77`, 0 anchors off, no missing assets |
| CONTRACT §3 | `check_template.lua`: 104 required names / classes, 0 missing (now `SelectedArt`); scan: 0 property-shadowing / 0 duplicate names; the 10 card attributes filled; 198 nodes (157 GuiObjects) | — |
| 11 sizes | — (same board maths as the import) | no section off screen, 0 new overlaps, Background covers, max section error 0.00 px, 77 labels none squeezed |
| Every part | — | 254 boxes vs the plan: worst 0.01 px, none over 0.5 px, none missing |
| Images | an Edit preview copy dressed like the frame (15 wells + the 15 Figma cards cloned from Templates): 133 pictures preloaded, 0 failed | no ImageLabel without an image |
| Look | `compare.jpg`: the Figma render (top) over the Edit capture (bottom), mean difference 5.1 / 255 (the viewport's board was 1137 x 640, upscaled) | — |

The preview copy and the probe / dump ScreenGuis were non-archivable, in StarterGui, destroyed in the same minute.

## 4. Files

| File | What |
|---|---|
| `template.lua` | the template builder (full source); `template_stage.lua` = the same without comments (what was staged) |
| `check_template.lua` | the CONTRACT §3 name / class check, node count, anchors, images, and the tree dump |
| `rename_selected.lua` | Card.Selected → SelectedArt + the property-shadow / duplicate-name scan of both drafts |
| `inv2-import-template-notes.md` | the notes sent to the lead and inv2-binder (a copy of the shared-notes file) |
| `tree.txt` | the built tree (Studio dump: parent design px, ids, visibility) |
| `preview_pages.lua` | the Edit preview copy dressed like the Figma frame (15 wells + the 15 Figma cards from `Templates`) |
| `compare.jpg` | the Figma render over the template's Edit capture |
| `CHANGES.md` | what changed in WIP, in order |
