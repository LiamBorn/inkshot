# INVENTORY (tabs) — Figma art for the Studio build (2026-11-17)

Source: Splatoon UI `6bTQxv11dp3IMSu63qjgwm` › NewInkShot › GROUP "Teleporting" `2214:1093` (the INVENTORY frame with
the ★ picks). The user's screenshot is `figma_user_screenshot.webp`. The build, the swap and every check are in
`reference/inventory_v3/build/CHANGES.md`.

How the art was made: clones of the frame's layers on my own temp page "TEMP inventory export (delete me)" (2327:2,
deleted by id afterwards; the user's frame was only read) laid out on one sheet, exported at 2× (`dl/sheet/a.png`),
cut by `rects.json` into `final/*.png` (`final/pieces.json`; contact sheets `final_contact*.jpg`), uploaded with
Studio's upload_image. All 23 ids preloaded OK.

| Piece | Used for | Asset |
|---|---|---|
| tabPlate | the tab plates (white = open tab) | rbxassetid://106364507022382 |
| outline_Legendary | the selected card's gold outline (rarity outlines off: OutlineByRarity = false) | rbxassetid://122355958024276 |
| outline_Common / Uncommon / Rare / Epic | rarity outlines behind the switch | 105994717439501 / 114856898092696 / 88779981902436 / 117764539461720 |
| selFace | the selected card's face | rbxassetid://71320026721010 |
| selFaceWhite | the face, white (recolourable) | rbxassetid://85760297599571 |
| badge | the NEW badge | rbxassetid://111848659835034 |
| restStrip | the card's name strip | rbxassetid://120695770491038 |
| underline | the INVENTORY underline | rbxassetid://121736145311966 |
| closeRim / closePlate | the X button | 111216915177060 / 91072027300634 |
| dividerTop / dividerBottom | the item-info dividers | 121580534944725 / 140596039579792 |
| actionRim / actionPlate | the OPEN / EQUIP / UNEQUIP button | 101508389564085 / 129555720912000 |
| emoteSil | the emote card picture (the frame's one DANCE silhouette, used for all six) | rbxassetid://117460852156299 |
| reused from the live game | count splat, coin, gem, coin / gem plus art, plus glyph | 130896131250780, 93848657319439, 136366662359174, 99429369803652, 98687008227841, 113292739733879 |

Not from Figma: the item pictures (crates, boosts, skins, titles) come from the game's own icons at run time.
