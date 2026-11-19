# Figma "Top5Players" (634:581) → WIP `StarterGui.UI.Drafts.Top5PlayersScreen` (2026-10-09)

## The request

The same as `../mvpwinner_export/README.md` (one request for both frames).

## Built

`Drafts.Top5PlayersScreen` (Enabled = false). The Figma background (Group 304, a mock screenshot) is skipped.

```
Screen
  Place1 … Place5        the five cards, 217 x 196 each, in the design's V line-up
    Stats
      Panel
        Art              the orange slime stats panel (one picture)
        ScoreRow   > Label "Score:"   + Value "13.3"
        KillsRow   > Label "Kills:"   + Value "13.3"
        AssistsRow > Label "Assists:" + Value "13.3"
        DeathsRow  > Label "Deaths:"  + Value "13.3"
    PlayerName  "LiamBorn"
    Rank        "1st" / "2nd" / "3rd" / "4th" / "5th"
```

| Card | Rank | Centre at 1080p |
|---|---|---|
| Place1 | 1st | (960.5, 892), the lowest, in the middle |
| Place2 | 2nd | (681.5, 843) |
| Place3 | 3rd | (1239.5, 843) |
| Place4 | 4th | (402.5, 794) |
| Place5 | 5th | (1518.5, 794) |

- **Parts:** 85 Frames, 5 ImageLabels, 100 TextLabels.
- **Anchors:** 0 that aren't 0.5, 0.5.
- **Asset:** one shared by all five panels, `rbxassetid://131415199807273` (`prepare.py` merged the five identical
  pictures).
- **Names in Figma:** Group 431/434/432/435/433 → Place1-5; Group 426 → Stats; Orange Slime Panel → Panel; Group
  427-430 → ScoreRow / KillsRow / AssistsRow / DeathsRow; Counter → Value. `fix_plan.py` centres PlayerName and Rank on
  their Figma boxes (they were left-aligned auto-width texts), so a longer name stays centred over its card. The look
  is unchanged.

## Pipeline

As in `../mvpwinner_export`. The plan was read in two parts (rows 1-40, then 41-90 in plan mode), then:
- `fix_plan.py`, then `prepare.py`;
- `gen_build.py Top5PlayersScreen "<figma>"` → `build.lua` (28017 bytes, checksum 2632598139).

The temporary Figma page was removed.

## Checks

| Check | Result |
|---|---|
| `probe.lua` at 11 sizes | all on screen, no overlaps, 0.00 px section error at 1080p; 50 labels, none squeezed |
| `inner.lua` (190 boxes) | worst 0.00 px |
| Visual | `compare.jpg` (Figma above, Studio below) |

## Editable

- **Parts:** plain Frames, ImageLabels and TextLabels in scale units, anchored 0.5, 0.5.
- **Panel picture:** swap `Panel.Art.Image` (per card or all five).
- **Texts:** edit PlayerName / Rank / the row Values (each is Frame > Shadow + Text).
- **Moving a card:** moving a Place frame moves its name, rank and panel together.
- **Readability:** the stats texts are small in the design (10 px Figma font); on phones they come out about 4 px
  tall.
