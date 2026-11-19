# Group 333 → `StarterGui.UI.MapVotingScreen` (WIP place, 2026-10-03)

**Re-imported later the same day** after the Figma design changed. The first import was removed
from WIP; its files are in `v1/`. Changes in the new design:

- a dark rounded `Panel` behind the cards (gradient, outline, drop shadow, splatter + shine
  textures at 5 %), now `VotePanel.Trim.Panel`, drawn above the stone art and below the cards;
- the cards are 400 px wide (were 415) at new positions; the lower four are no longer inside the
  panel art in Figma (they are still gathered under `Slots`);
- 11 of the 16 pictures were unchanged and reuse the first import's uploads; 5 are new
  (`assets.json` lists both).

Source: Figma "Splatoon UI" › Gameplay HUD › **Group 333** (node `326:6290`, 1920×1080 at 7124, 7523):
the "Map Voting (0)" window with six map slots, vote splats and the close button. (Not the
"Group 333" inside Group 324, which holds the five ink splats.)

Not imported: **Group 304** (`326:6291`), the baseplate screenshot behind the window.

Built with `../figma_import/` (planner.js → sprite sheet → slice.py → upload → builder.lua, run from
this folder's `build.lua` through HttpService). `plan.lua` is the element list; `assets.json` the ids.

## What was built

```
StarterGui.UI.MapVotingScreen     ScreenGui, Enabled = false (like the other UI templates)
  Scaler                          LocalScript: outlines / shadows / big text, close button hover / press
  Screen
    VotePanel                     the window: centred, aspect-locked
      Drip1..Drip3                jelly drips under the panel (images)
      Trim                        panel art: Body (stone panel + outline + glow), Jelly (texture),
                                  Rim (inner light outline, white image tinted with ImageColor3),
                                  Panel (dark backing for the cards: Splatter, Shine, Outline)
      CloseBtn                    ImageButton: Drip, Face, Icon, StateHovered, StatePressed (images)
      Slots                       the six map cards
        Slot1..Slot6              Frame (dark gradient, outline, rounded, small drop shadow) with
                                  Outline (light border) > Shine (stripe texture, 5 %),
                                  MapNameShadow + MapName "Name"
        Slot2.Vote1..Vote3        vote markers: Splat + Icon images (Vote2 / Vote3 tilted)
      TitleShadow, Title          "Map Voting"
      VoteCountShadow, VoteCount  "(0)"
```

Changes from the Figma layer tree, to make it easier to edit:

- Slots: in Figma only the top two cards were in a group ("Group 334"); the other four and the "(0)"
  text were inside the panel art's "Gloss" layer. All six cards are now `Slots.Slot1`..`Slot6`
  (row by row; Figma called every card "Slot1") and both titles sit on `VotePanel`.
- "NetWorthPanel" (copied from the shop screen) is `VotePanel`; card texts are `MapName`; the vote
  groups are `Vote1`..`Vote3` with `Splat` and `Icon`; the close button's "Frame" is `Face`.
- Containers are sized to what they hold. The Figma frames were much smaller than their contents
  (NetWorthPanel was 264×788 around a 1016-wide panel), so their Studio selection boxes now match
  what is drawn.

## Editable

- Every card is a native Frame (UIGradient, UIStroke, UICorner, UIShadow), so you can recolour it,
  resize it or drop a map picture into it (add an ImageLabel under the card, e.g. above `Outline`).
- Texts are TextLabels in FredokaOne with the Figma outline and a "Shadow" copy 1.7 px lower.
  Change both the label and its Shadow.
- Pictures: only the panel art, drips, close button layers, card shine and vote splats/icons.

## Scaling

`VotePanel` is one aspect-locked frame centred on the screen, so the whole window scales evenly
with the screen (min(width/1920, height/1080)) and keeps its layout. The Scaler keeps outlines and
shadows in proportion and draws texts over 100 px (the title at 1440p and up) with a "BigText"
UIScale.

Checked in Studio (re-import) with an unsaved copy at each size: VotePanel, Trim, Panel, Slots, all
six cards and CloseBtn within 0.05 design px of Figma; nothing off screen; all texts fit.

| screen | scale | Title | MapName |
|---|---|---|---|
| phone 844×390 | 0.361 | 31 px | 14 px |
| iPad 1180×820 | 0.615 | 53 px | 24 px |
| 1920×1080 / ultrawide | 1 | 86 px | 40 px |
| 4K 3840×2160 | 2 | 173 px | 80 px |

## Planner PARAMS

```js
{ root: '326:6290', skip: ['326:6291', '326:6460'], tint: true, pad: 8, sheetWidth: 1900,
  move: { '326:7153': '326:6422', '326:7155': '326:6422', '334:211': '326:6453', '326:7228': '326:7180',
          '326:7224': '326:7180', '326:7236': '326:7180', '326:7232': '326:7180' },
  rename: { '326:6422': 'VotePanel', '326:7153': 'Title', '326:7155': 'VoteCount', '326:7180': 'Slots',
    '326:7156': 'Slot1', '326:7168': 'Slot2', '326:7228': 'Slot3', '326:7224': 'Slot4',
    '326:7236': 'Slot5', '326:7232': 'Slot6', '326:7242': 'Vote1', '326:7246': 'Vote2',
    '326:7249': 'Vote3', '326:7129': 'Face', '326:7119': 'Drip' },
  scoped: [
    { roots: ['326:7156', '326:7168', '326:7228', '326:7224', '326:7236', '326:7232'], map: { 'Header': 'MapName' } },
    { roots: ['326:7242', '326:7246', '326:7249'], map: { 'image 6': 'Splat', 'image 8': 'Icon' } } ] }
```

The first sheet export came out with the panel Body and Rim missing and two vote splats stretched:
`resize()` on the sheet frame applied the copied layers' constraints. planner.js now pins each copy
(MIN constraints) and uses `resizeWithoutConstraints`; the sheet was rebuilt before uploading.
