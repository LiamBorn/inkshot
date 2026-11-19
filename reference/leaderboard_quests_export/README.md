# Figma "Leaderbord&Quests" (668:146) → WIP `StarterGui.UI.Drafts.LeaderboardQuestsScreen` (2026-10-10)

## The request

> Within Splatoon UI from Figma and under the Page "Gameplay HUD" please import the frame all of
> "Leaderboard&Quests". Import it to WIP owned by Night X Liam … scaled correctly for Mobile, Console, and PC …
> editable … anchor point to 0.5,0.5

In Figma the group is spelled "Leaderbord&Quests". In Studio it is `Drafts.LeaderboardQuestsScreen` (Enabled = false).
The Figma Background (a mock screenshot) is skipped.

## Built

```
Screen
  Weapons                      the design's empty 300 x 400 frame (a placeholder; nothing drawn)
  Quests
    Panel                      dark gradient card, 3 px outline, drop shadow, rounded 18
      Shine                    the diagonal shine stripes (picture, 86 % transparent)
      Title "QUESTS!"          tilted -5°
      Subtitle "Pick a landing spot"
      Quest1 / Quest2 / Quest3
        Band                   faint white band (95 % transparent)
        Progress > Bar         the progress bar (grey gradient, outline, rounded)
          Fill                 green gradient, 30 % (resize its width for the progress)
            Gloss
          Count "5/20"
        Description "Get 20 kills with a random picked up enemy gun"
        Sunburst, Coin         pictures
        Reward "500 Coins"
      Timer "7D 23H 59S" / "Till reset"
  Leaderboard
    Panel                      the same card, 900 x 700
      Shine
      Row1 … Row8 > Bar        a row bar (gradient, outline) with Outline +
        Player, Score, Kills, Deaths, Assists
    Header > Bar > Outline + Player, Score, Kills, Deaths, Assists   the column titles
```

- **Parts:** 102 Frames, 8 ImageLabels, 109 TextLabels; every GuiObject anchored 0.5, 0.5.
- **Assets:**

  | Picture | Asset |
  |---|---|
  | Quests shine | `rbxassetid://108212137542607` |
  | Leaderboard shine | `rbxassetid://123769593471661` |
  | Sunburst (all three quests) | `rbxassetid://83756531369186` |
  | Coin (all three quests) | `rbxassetid://116014710724627` |

- **Native parts:** the cards, bands, progress bars and row bars are plain Frames (UIGradient, UIStroke, UICorner,
  UIShadow), so they can be recoloured and resized.
- **Texts:** all FredokaOne TextLabels (Shadow + Text pairs where the design has an outline / drop shadow).

## Pipeline

The figma_import kit, as in `../mvpwinner_export`:
1. **Plan:** `params.json` renames by id: the rows' five cells left to right, Quest1-3 and their parts (scoped).
   Read in two parts (rows 1-45, then 46-115 in plan mode).
2. **`fix_plan.py`:**
   - the Timer's line separator (U+2028, which Roblox draws as a box) becomes a newline;
   - the number columns (Score / Kills / Deaths / Assists, header and rows) are centred on their Figma text boxes;
   - each row's cells get a fixed column width for live values: Player 230 px (left edge kept), Score 140, the others
     100. The sample text's boxes were as narrow as 25 px ("2").
3. **Pieces:** `prepare.py`: 8 pictures → 4 uploads.
4. **Build:** `gen_build.py LeaderboardQuestsScreen "<figma>"` → `build.lua` (32323 bytes, checksum 262028731).

The temporary Figma page was removed.

**Gotcha:** a `use_figma` return that slices text can cut an emoji / surrogate pair in half. The response then fails
as "Invalid JSON: EOF while parsing a string". Replace non-ASCII before slicing.

## Checks

| Check | Result |
|---|---|
| `probe.lua` at 11 sizes | all on screen, no overlaps, 0.00 px section error at 1080p; 57 labels, none squeezed |
| `inner.lua` (219 boxes) | worst 0.17 px |
| Visual | `compare.jpg` (Figma above, Studio below, with the game's UiScale applied) |

## Editable

- **Parts:** plain Frames / ImageLabels / TextLabels in scale units, anchored 0.5, 0.5.
- **Progress:** a quest's progress is `Progress.Bar.Fill` width (its X scale); edit `Count`.
- **Leaderboard:** cell texts are `RowN.Bar.Player` / `Score` / `Kills` / `Deaths` / `Assists` (Shadow + Text).
- **Pictures:** swap `Coin.Image` / `Sunburst.Image`.
- **Not wired:** like the other imports, this is a Drafts template; nothing reads it yet.
