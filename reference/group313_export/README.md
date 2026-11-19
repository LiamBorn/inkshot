# Group 313 → `StarterGui.UI.ResultsScreen` (WIP place, 2026-10-03)

Source: Figma "Splatoon UI" › Gameplay HUD › **Group 313** (node `171:366`, 1920×1080), the VICTORY!
results screen: title, coverage bar (LIME / MAGENTA with percentages and the WIN badge), two team
tables of five player rows, the XP panel and the LOBBY button.

Not imported: **Group 304** (`171:367`), the baseplate screenshot with a rounded grey border behind
everything. It is a mock of the game world, like the backgrounds of the other screens.

Built with the generic pipeline in `../figma_import/`: `planner.js` (run through use_figma) →
one sprite sheet → `slice.py` → upload → `builder.lua`. The planner PARAMS are at the end.

## What was built (412 objects)

```
StarterGui.UI.ResultsScreen        ScreenGui, Enabled = false (like the other UI templates)
  Scaler                           LocalScript: outline / shadow sizes, big text (see "Scaling")
  Screen
    Board                          16:9 frame, aspect-locked and centred: everything below is in it
      Splat, Drop1..Drop3          ink splat behind the title: white images tinted grey (ImageColor3)
      Title                        rotated -4°: Shadow + Text "VICTORY!"
      Coverage                     the team bar
        Background_Frame           BarHolder_Image (track), MiddleBar_Frame (light outline),
                                   LeftFill / RightFill (team fills), Divider,
                                   RightName / RightPercent ("MAGENTA" / "55.5%")
        WinBadge                   Crown (tinted image) + Label "WIN", rotated -3°
        LeftName / LeftPercent     "LIME" / "55.5%"
      LeftTeam, RightTeam          Row1..Row5 each:
        RowN.Background_Frame        BarHolder_Image, MiddleBar_Frame,
                                     TurfBar (TurfTrack + TurfFill), PlayerName, Turf,
                                     TurfUnit "P", Splats, Deaths
        Row2.YouBadge                the "YOU" tag
      Xp                           XP panel: Background_Frame (XpBar = XpTrack + XpFill,
                                   XpGained "+0 XP", XpToNext), LevelBadge (LvLabel "Lv." + Level "4")
      LobbyBtn                     ImageButton: Background_Frame + Label "LOBBY"
```

Every text pair with a "Shadow" and a "Text" label is Figma's two-layer title: a black copy a few
pixels lower behind the white text. Change both when editing the words.

The row names follow the code widget `Widgets/ResultsScreen` (Turf, TurfBar / TurfFill, Splats, Deaths,
You). Its "Name" is `PlayerName` here: a child called "Name" can't be reached as `row.Name`, which
returns the frame's own Name. That widget still builds its own UI in code; it does not use this
template yet.

## Native, not images

Only the splat, the three drops and the crown are images (`assets.json`). They are white, so
`ImageColor3` recolours them, for example to the winning team's colour. Everything else is rebuilt
natively, so it can be resized, recoloured or given images in Studio:

- bars and panels: Frame + UICorner + UIGradient + UIStroke (Border, Outer or Inner like Figma);
- Figma's inner shadows (white at 25 %, blur 20, 4 px down, spread 10): `UIShadow` with
  `Inset = true` and Spread 20 (Roblox's Spread is the total growth, Figma's is per side);
- texts: TextLabels in FredokaOne (Figma Fredoka Bold), black `UIStroke` outlines where Figma
  has them. Each label's box is one line tall, so changing its Text keeps the same size.

## Scaling (mobile, console, PC)

- The whole screen sits on one 16:9 **Board** (UIAspectRatioConstraint, FitWithinMaxSize) inside the
  device safe area, and everything in it is sized in scale. The columns stay lined up on every
  screen: phones and ultrawide monitors get side margins, iPads get margins above and below.
- The **Scaler** LocalScript keeps outline widths and shadow blur / offset in proportion
  (`BaseThickness`, `BaseBlur`, `BaseOffset`, `BaseSpread` attributes, authored at 1920×1080).
- Roblox draws text at most 100 px tall. "VICTORY!" is 156 px at 1080p, so one-line labels
  (`FitLine` attribute) that need more than 100 px are drawn at 100 px and enlarged with a
  `BigText` UIScale by the Scaler. In Edit mode no script runs, so Studio shows "VICTORY!" capped at
  100 px; in game it has its Figma size.

## Differences from the Figma layer data

- Figma shows the row texts and XP text in Title Case: the "p" after the points displays as "P", and
  "2,140 XP to next level!" as "2,140 XP To Next Level!". The labels use the displayed text.
- Row 2's bar has no black outline in Figma (the other rows do). Kept as designed.
- The WIN badge is rotated, so it does not clip its children (Roblox can't clip rotated frames).

## Checked (Studio, 2026-10-03)

An unsaved copy was resized to each screen size with its Scaler running:

| screen | board | section error | outside board | texts that don't fit | VICTORY! | player name |
|---|---|---|---|---|---|---|
| phone 844×390 | 693×390 | 0 px | 0 | 0 | 56 px | 14 px |
| iPad 1180×820 | 1180×663 | 0 px | 0 | 0 | 95 px | 24 px |
| 1920×1080 | 1920×1080 | 0 px | 0 | 0 | 156 px (100 × 1.56) | 40 px |
| ultrawide 2560×1080 | 1920×1080 | 0 px | 0 | 0 | 156 px | 40 px |
| 4K 3840×2160 | 3840×2160 | 0 px | 0 | 0 | 312 px (100 × 3.12) | 80 px |

"Section error" compares Splat, Coverage, both team tables, Xp and LobbyBtn with their Figma
rectangles. Outlines scale with the screen (VICTORY!'s 8 px outline is 2.9 px on the phone, 16 px at 4K).
No Studio screenshot was taken: `screen_capture` timed out every time that day, even with the
screen hidden.

## Planner PARAMS

```js
{ root: '171:366', skip: ['171:367'], tint: true, pad: 8, sheetWidth: 1900,
  rename: { '173:444': 'Title', '173:427': 'Drop1', '173:428': 'Drop2', '173:429': 'Drop3',
    '228:320': 'Coverage', '228:324': 'LeftFill', '228:325': 'RightFill', '228:326': 'Divider',
    '228:327': 'WinBadge', '228:332': 'LeftName', '228:338': 'LeftPercent', '228:341': 'RightName',
    '228:344': 'RightPercent', '228:535': 'LeftTeam', '228:599': 'RightTeam',
    '228:348': 'Row1', '228:395': 'Row2', '228:417': 'Row3', '228:431': 'Row4', '228:443': 'Row5',
    '228:600': 'Row1', '228:612': 'Row2', '228:626': 'Row3', '228:638': 'Row4', '228:650': 'Row5',
    '228:455': 'Xp', '228:462': 'XpGained', '228:464': 'XpToNext', '228:469': 'LevelBadge',
    '228:470': 'LvLabel', '228:472': 'Level', '229:662': 'LobbyBtn', '229:674': 'Label' },
  scoped: [
    { roots: ['228:535', '228:599'], map: { 'Nighty': 'PlayerName', '1,520': 'Turf', 'p': 'TurfUnit',
      '10': 'Splats', '5': 'Deaths', 'Group 322': 'TurfBar', 'Group 322/MainBar_Image': 'TurfFill',
      'Group 322/BarHolder_Image': 'TurfTrack', 'Win Badge': 'YouBadge' } },
    { roots: ['228:455'], map: { 'Group 322': 'XpBar', 'Group 322/MainBar_Image': 'XpFill',
      'Group 322/BarHolder_Image': 'XpTrack' } } ] }
```

Builder META: `{ Screen = "ResultsScreen", Figma = "Group 313 (171:366)", Board = true }`.
(The first build used 'Name' for the player labels; they were renamed to PlayerName in Studio.)

## Files

- `figma_group313.png`: Figma render of the group (1920×1080), for comparison.
- `sheet.png`, `pieces/`: the exported sprite sheet (2×) and its slices; `assets.json`: uploaded ids.
