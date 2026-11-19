# Figma "GameplayPolishing2.0" (578:413) → WIP `StarterGui.UI.Drafts.GameplayPolishing20Screen` (2026-10-08)

## The request

> Within Splatoon UI from Figma and under the Page "Gameplay HUD" please import the frame all of
> "GameplayPolishing2.0". Import it to WIP owned by Night X Liam … scaled correctly for Mobile, Console, and PC …
> editable … anchor point to 0.5,0.5

## Built

`Drafts.GameplayPolishing20Screen` (Enabled = false). The Figma "Background" (a mock screenshot) is skipped.

**"Rectangle 9754"** (590:633) is included as `DarkPlate`. It is a page-level layer over the frame, not inside the
group, and shows in the user's screenshot as the dark fading strip at the right.

```
Screen
  KillFeed
    Shine
    Content
      Killer "Liam"            lime, Montserrat Black Italic
      Weapon                   picture
      Victim "GamesChief08"    magenta
    Outline
  BottomBar
    ModeBar                    Shine, Outline
    MeleeShortcut > QuickMeleeKey
      Label "Quick Melee"
      Keycap > Key "F"
    LeaderboardShortcut > LeaderboardKey
      Label "Leaderboard"
      Keycap > Key "TAB"
  DarkPlate                    picture, -90°
```

- **Parts:** 16 Frames, 4 ImageLabels, 10 TextLabels.
- **Anchors:** 0 that aren't 0.5, 0.5. UI still has 12 screens.

## Pipeline

As in `../monetization_export`:
1. `params.json` / the planner → `plan_raw.lua` / `rects.txt`.
2. The 2× sheet goes through `prepare.py` → `final/`, 4 pieces.
3. `uploads.json` holds the ids.
4. `gen_build.py` → `build.lua` (21996 bytes, checksum 4008522644).

The temporary Figma page was removed.

## Checks

| Check | Result |
|---|---|
| `probe.lua` at 11 sizes (iPhone SE … 4K) | All on screen, no new overlaps, 0.00 px section error at 1080p |
| `probe.lua` text | 6 labels, none squeezed |
| `inner.lua` (30 boxes) | Worst 0.00 px |
| Visual | `studio_preview.jpg` vs `figma_reference.webp` |
