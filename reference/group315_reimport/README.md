# Group 315 → `StarterGui.UI.LobbyScreen`, re-imported (WIP place, 2026-10-03)

Re-imported from Figma "Splatoon UI" › Gameplay HUD › **Group 315** (`188:731`, the lobby HUD) after
the design changed, replacing the first import (made by another session; its files are in
`../group315_export/`). The old screen was removed from WIP after the new one was checked.

What changed in Figma:

- the plates are new layers (`339:216` Orange, `339:249` Lime, `339:282` Purple): jelly blobs with
  drips and a dark key-hint bar; the MODES / SPAWN / PASS words are gone and only the lime bar says
  "Press F";
- the side buttons (`266:4634` Loadout, `266:4688` Shop, nested in Loadout's art, and `266:4766`
  Inventory) are unchanged and lost their hover / press layers.

Not imported: Group 304 (`188:732`, the baseplate mock) and `260:1856`, an empty old "LimePlate" frame.

## What was built

The same layout and names as the first import:

```
StarterGui.UI.LobbyScreen         ScreenGui, Enabled = true (as the screen it replaced)
  Scaler                          LocalScript: outlines / shadows / big text, button hover / press
  Screen
    SideButtons                   left edge, vertically centred, aspect-locked
      LoadoutBtn / ShopBtn / InventoryBtn   ImageButtons
        Drip1, Drip2, Frame       jelly button art (images)
        Icon                      the blaster picture: change its Image
        TitleShadow, Title        "Loadout" / "Shop" / "Inventory"
    BottomPlates                  bottom edge, centred, aspect-locked
      OrangePlate / LimePlate / PurplePlate   ImageButtons (connect .Activated)
        Drip1, Drip2, Plate       images
        Pill                      dark key-hint bar: Frame + UIGradient + UIStroke + UICorner,
                                  Outline; LimePlate's has PressFShadow + PressF "Press F"
```

Differences from the first import: titles are `TitleShadow` + `Title` labels side by side (the first
import used a `Title` frame holding `Shadow` + `Text`), the key-hint bars are native frames instead of
images, and there are no hover / press layers because Figma no longer has them.

## Checked (Studio, unsaved copy at each size)

| screen | side buttons | plates | |
|---|---|---|---|
| phone 844×390 | x 16, y 92–298 | x 289–555, bottom 364 | scale 0.361 |
| iPad 1180×820 | x 22, y 235–585 | x 363–816, bottom 766 | scale 0.615 |
| 1920×1080 | x 36, y 256–824 (Figma) | x 591–1328, bottom 1008 (Figma) | scale 1 |
| ultrawide 2560×1080 | x 48, y 256–824 | x 911–1648, bottom 1008 | scale 1 |
| 4K 3840×2160 | x 72, y 512–1648 | x 1182–2656, bottom 2017 | scale 2 |

Inside each section every part is within 0.05 design px of Figma; the two sections never overlap;
nothing is off screen; all texts fit.

## How it was made

`../figma_import/` (planner.js → sprite sheet → slice.py → upload → builder.lua, run from this
folder's `build.lua` through HttpService). Planner PARAMS:

```js
{ root: '188:731', skip: ['188:732', '260:1856'], extra: ['266:4634', '266:4766'], tint: true,
  cut: ['266:4688'],                       // Shop: out of Loadout's art, rebuilt in SideButtons
  groups: [{ name: 'SideButtons', members: ['266:4634', '266:4688', '266:4766'] },
           { name: 'BottomPlates', members: ['339:216', '339:249', '339:282'] }],
  buttons: ['339:216', '339:249', '339:282'],
  rename: { '266:4634': 'LoadoutBtn', '266:4688': 'ShopBtn', '266:4766': 'InventoryBtn' } }
```

The three side buttons share their art, so 21 pictures became 13 uploads (`assets.json`).
