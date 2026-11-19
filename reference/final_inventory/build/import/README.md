# inv-import: the FinalInventory Figma import + runtime template (WIP, 2026-11-04)

Session inv-import of the FinalInventory build (`../CONTRACT.md` §2 / §3). The request: the user's "import this frame
from Figma into Studio, make sure its scaled for all devices Mobile, Console, and PC" for the approved plan
`../../PLAN.md` (all 33 ★ picks), then "Open up multiple chats/worktrees".

| Instance (WIP, both Enabled = false) | What |
|---|---|
| `StarterGui.UI.Drafts.InventoryScreen_FinalImport` | the Figma import of FInalInventory `1606:1144`, checked at 11 sizes. Record: `../../../final_inventory_figma_export/README.md` |
| `StarterGui.UI.Drafts.InventoryScreen_Final` | the runtime template: one ScreenGui holding the Frame `Final` with the CONTRACT §3 tree (this file) |

Nothing live changed: the live `UI.InventoryScreen`, every script and every spec are untouched. At the swap the lead
moves `Final` into `UI.InventoryScreen` and sets the gui attribute `Look = "Final"`.

## 1. The template (`template.lua`)

`template.lua` builds the CONTRACT §3 tree from scratch in design px (the 1920 x 1080 board from the frame's Base Color
corner), converted to Scale, AnchorPoint 0.5, 0.5 on every GuiObject (0 off). It reuses the import's uploads and the
white art of `make_art.py`; it refuses to overwrite.

ScreenGui `InventoryScreen_Final`, as the live `InventoryScreen`: Enabled false, DisplayOrder 0 (ScreenPolicy sets 42 at
run time), IgnoreGuiInset, ResetOnSpawn false, Sibling, DeviceSafeInsets, ClipToDeviceSafeArea, SafeAreaCompatibility
FullscreenExtension; attributes DesignWidth / DesignHeight / Figma / Version / Note. `Final` carries Version
"InventoryFinal", Figma "1606:1144 FInalInventory", DesignWidth 1920, DesignHeight 1080 and is hidden (the binder shows
it). The live `InventoryScreen.Scaler` (never runs in game: screens are cloned script-free, `UiScale` does its job)
only reads `BaseThickness` / UIShadow attributes, `FitLine` labels and `StateHovered` / `StatePressed` children: the
template uses `FitLine` on every one-line label and `BaseThickness` on the FocusRing strokes, and no State* names.

The full tree with every box (parent design px), rotation, image id, tint and transparency: [`tree.txt`](tree.txt).
In short:

```
Final
  Background               #FF5C5C, the whole screen; Pattern (Crop: covers any aspect)
  Board                    16:9, centred (UIAspectRatioConstraint)
    SplatsBehind           the full board; TopRight / BottomRight / BottomLeft: white splat #49F365, Rotation -12 / -10 / 18
    Grid                   ScrollingFrame (190, 135, 1540 x 820), no bar; attrs SlotOrigin (70, 70), SlotStep (294, 381)
    Left > BackBtn         Pose, Splat (hidden, #FF3D5E, left end, under the art), Art (white, #FF3D5E), Label "BACK"
    Right > Coins, Gems    Holder, Icon, Amount (right-aligned), PlusBtn { Pose, Splat (hidden, gold / blue), Art, Plus },
                           Gain (hidden "+2,500")
    Popup  (hidden)        Pose; Flash { Ink1, Ink2 hidden }; Box (attr Panel); CloseBtn { Pose, Splat (red), X };
                           Title; Art; Owned; Desc (hidden) { Bg, Line1, Line2 }; List (hidden) { Row1..Row5 { Bar,
                           Tier, Skins, Track > Fill, Chance } }; ContentsBtn / Open1..Open3 { Pose, Art, Texture,
                           Splat (hidden), Label, [Spinner (hidden)] }; Notice (hidden)
    Empty  (hidden)        TitleShadow, Title, Sub, ShopBtn { Pose, Splat (hidden), Art, Label "SHOP" }
    FlyLayer               the full board, transparent
    FocusRing (hidden)     white 4 px UIStroke + Glow (green 10 px at 55 %), corners 12 / 14 (FinalSettings' ring)
  Templates (hidden, 16:9) > Card   Pose, Lift, Plate, Face, Shade, Texture, Art, ItemName, Subtitle, Count { Splat, Label }
```

### Differences from CONTRACT §3 (sent to the lead and inv-binder)

1. **No `Popup.BorderSplat`.** The user removed it from the frame (`Splats On Border` `1637:51` no longer exists; the
   plan's picks render still had it). The lead's call: follow the frame as it is now.
2. **`PlusBtn` holds `Plus`** (ImageLabel: the Figma "+" glyph, white, tinted #1A1A1A) instead of a TextLabel
   `Label "+"`: the Figma "+" is a vector, not text.
3. **Extra parts:** `Templates.Card.Lift` (black hover shadow 0,8,r12 for M2's "its shadow deepens": ImageTransparency
   1 at rest, 0.5 = the plan's 50 %; inv-binder drives it), `Empty.TitleShadow` (the title's 0,4 drop shadow at 25 %),
   Grid attributes `SlotOrigin` / `SlotStep`, `Popup.Box` attribute `Panel`.
4. **`Popup.Box`'s box includes its shadow:** (-12.5, 59.32, 661 x 334) in the Popup; the panel itself is
   `Rect(12.5, 8.68, 648.02, 316.84)` inside it (attribute `Panel`) = the Popup's (0, 68, 635.52 x 308.16) = `Flash`'s box.
5. **Every splat uses `130896131250780`**: FinalSettings' 384 px upload of the same Map Voting voter splat (`c0c1118a`,
   alpha identical to the Figma source, RGB 255), sharper than MapVotingScreen's 256 px `104354803303416`; ScaleType
   Crop (Figma FILLs the square image into its rect).
6. **Splat spots measured in Figma** (CONTRACT §3 quoted the preview): CONTENTS' centre is (-6.2, 30.5) = 6.2 px LEFT of
   the button (the contract text said "5.3 px in"), Rotation -28.99 (Figma 31 once the button turns 2°); the amounts'
   centre (-9.16, 27.84) (the preview's -8.7, 28), Rotation -30.5 (Figma 32.5 when turned). BACK / SHOP splats: the
   preview's left-end recipe (7.5 % of the height in, 1.43 x the height, Rotation -9), under the art. Order inside
   CONTENTS / amounts = the preview's: Art, Texture, Splat, Label, Spinner.
7. **Grid:** CanvasSize `fromScale(1540 / 1920, 820 / 1080)`. CanvasSize Scale is relative to the ScrollingFrame's
   PARENT (the Board), so this makes the canvas exactly the Grid's box at rest (inv-binder sets its own CanvasSize).
   The first build had (1, 1) = the whole Board; fixed in place (`CHANGES.md`).
8. **Text boxes are the text size tall** (TextScaled + FitLine, height = Figma size x 1.155): ItemName 23.8, Subtitle
   17.4 (the contract said 25 / 18).
9. **Face / Box / buttons:** the Face box includes its baked shadow (-3, -1, 276 x 341), the face itself at (4, 4); the
   button Art boxes include theirs (-7, -3, w + 14 x 64). Textures are full-alpha white halftone (ImageTransparency
   0.75 = the Figma 25 %): card (123, 4, 143 x 144.5), buttons the visible cut (55.5 x 50) at their right end.

## 2. The pictures (asset ids)

New uploads for the template (`art/`, made by `make_art.py` from the Figma renders; `art/uploads.json`):

| Picture | Asset | What | Check |
|---|---|---|---|
| `face_white.png` 552 x 682 | 79226514636401 | card face + its 0,2,r6 35 % shadow, white (tint = face colour) | re-tinted vs the 5 Figma faces: mean 0.03, max 3.5 / 255 |
| `face_flat.png` 524 x 654 | 132701100960200 | the face shape alone (Shade: #151515 + UIGradient) | Shade vs Figma: mean 0.42, max 2.1 / 255 |
| `b159_white.png` 346 x 128 | 87882435959916 | CONTENTS / SHOP shape + 0,4,r6 shadow | re-tinted vs Figma: mean 0.03, max 2.1 |
| `b75_white.png` 178 x 128 | 115144215140501 | amount shape + shadow | mean 0.04, max 1.8 |
| `tex_face.png` 286 x 289 | 136000448795295 | bold halftone (3983a07f) cut to the face's top-right corner, full alpha | at 25 % vs Figma's Card Texture: mean 0.53, max 9.5 (dot edges) |
| `tex_b159.png` / `tex_b75.png` 111 x 100 | 105813064831343 / 99881080723967 | the halftone cut to a button's right end | |
| `lift.png` 596 x 722 | 108576240100748 | black hover shadow of the face, 0,8,r12 (sigma fitted on Figma's own r6 shadow: 0.417 x radius) | |
| `spinner.png` 96 x 96 | 139271807416787 | the preview's ring: white at 35 % + a white top quarter | |

Reused (no upload): the import's Pattern 106587551658859, Box 93649113031180, BACK 136020789390784, coin / gem holders
84243658160584 / 138792083254063, "+" tiles 99429369803652 / 98687008227841, "+" glyph 113292739733879, coin icon
93848657319439, gem icon 136366662359174, Desc Bg 134139734667547, card plate 72761593329626; the shared splat
130896131250780; InkSplat.Art.Splats[1] / [2] 100490368720940 / 99892032649095 (Flash.Ink1 / Ink2); the sample crate
picture = InventoryModel.CrateIcons.KoiCrate 84947905280829.

## 3. Checks

| Check | Import (`_FinalImport`) | Template (`_Final`) |
|---|---|---|
| Build | checksum-verified stage, `Frame=28 ImageButton=19 ImageLabel=86 TextLabel=49`, 0 anchors off, no missing assets | checksum-verified stage, `Frame=38 ImageButton=10 ImageLabel=46 ScrollingFrame=1 TextLabel=37`, 0 anchors off, 0 property-named children |
| 11 sizes (iPhone SE … 4K) | no section off screen, 0 new overlaps, Background covers at every size | same (a copy with the pop-up open and the 7 Figma cards placed from `Templates.Card`) |
| 1080p vs design | max section error 0.00 px; every part 0.00 px (182 boxes, rotation-aware) | max section error 0.00 px |
| Texts | 48 labels, none squeezed | 57 labels, none squeezed |
| Images | no ImageLabel without an image | every id has a local source; see §4 for the load check |
| Look | — | `compare.jpg`: the Figma render (top) vs the template redrawn from its Studio layout (bottom), mean difference 1.67 / 255 |

## 4. What was not possible today / owed

- **Edit captures and image preloads:** the Mac's screen was locked from ~18:00 EST (`CGSSessionScreenIsLocked`), so
  Studio stopped drawing (tweens frozen, every `PreloadAsync` pending, even for long-live ids). `compare.jpg` is therefore
  the Studio layout dump redrawn locally with the same pictures (`check/redraw.py`, the importer's documented fallback),
  not a screen capture.
- **Image loads (partial):** a per-image `ContentProvider:PreloadAsync({ImageLabel})` of the 46 ids used by both drafts
  (00:00Z, Studio behind the Claude window / the screen re-locking): 18 Success, 0 failed, the rest still pending when
  Studio's MCP link dropped again. Every id is either an `upload_image` result or an id live screens already show.
- **Handed over to the lead** (00:2xZ, the Mac out of memory; the lead runs them in its integration check). Owed in Studio (the link dropped again at 00:08Z right after inv-import got the push lock; released unused):
  `d.InventoryScreen_Final.Final.Board.Grid.CanvasSize = UDim2.fromScale(1540 / 1920, 820 / 1080)` (template.lua v2
  has it), clearing the check attributes ProbeResult / LoadCheck / InnerDump on both drafts, and the rest of the
  image-load check of the 46 ids.
- Not live, not wired: the binder (inv-binder), ink / layout / specs and the swap are the other sessions' and the lead's.

## 5. Files

| File | What |
|---|---|
| `template.lua` | the template builder (23,601 bytes, checksum 3848821284; `template_v1.lua` = the first build, Grid canvas (1, 1)) |
| `make_art.py`, `art/` | the white template art + `art/checks.json` + `art/uploads.json` |
| `tree.txt` | the built tree (Studio dump) |
| `preview_template.lua`, `dump_tree.lua` | an Edit preview copy dressed like the Figma frame; the tree dump |
| `check/template_dump.json`, `check/redraw.py`, `check/studio_redraw.png`, `check/diff_x4.png`, `compare.jpg` | the look check |
| `CHANGES.md` | what changed in WIP, in order |
