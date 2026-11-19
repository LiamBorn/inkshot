# Match-end look tweaks: bigger stats, black meter track, round fill ends (WIP place, 2026-10-09)

## The request

> Scale up the stats to see it more clearer (See first image)
>
> Change the color of the background of the 2nd image to a black background, also change the corner radius on the
> to fit the entire bar (See 2nd image)

The screens are the live match-end show's (reference/match_end, the "Match ending screen plan" session). Its lead
OK'd these template edits. No script changed. `look_edits.lua` makes all of them; it is idempotent, and the old
values are kept in `Was…` attributes.

## What changed

### Top5PlayersScreen: bigger stats

- **Panels:** each `PlaceN.Stats` (the slime panel and its Score / Kills / Assists / Deaths rows) is **1.6×** the
  imported size: 165 × 80 → 264 × 128 design px, the row text 11.6 → 18.6 px at 1080p.
- **Position:** the panel now sits right under the rank (its top 2 design px inside Rank's box, below the glyphs).
  It overhangs the card's bottom; neighbouring panels keep a 15 px gap.
- **Unchanged:** the names and the binder. The card pops scale by Size from the bind-time sizes.

### JudgingMeterScreen: black track

- `Bar.Track` (new): a black pill (RGB 10, 7, 18, the HUD's black; UICorner 0.5) over the bar art's grey track
  (1719 × 116 design px).
- **Order:** it is above the bar art (ZIndex 3) and under the fills, markers and splash (Meter is a later section).
- **Entrance:** the binder fades and slides it with the bar.
- **Colour:** recolour it with its BackgroundColor3.

### JudgingMeterScreen: fill ends that fit the bar

- **Cause:** the fills' 9-slice (SliceCenter 2, 1, 940, 160 of the 1024 × 161 art) drew the outer end as one round
  corner and one square one. The grey showed through, and the left fill (turned 180°) was mirrored
  (`ends_before.jpg`).
- **Fix:**
  - new art `art/FillPill.png` (`rbxassetid://93496892079520`): the same white texture, cut into a pill with
    half-circle caps (radius 79.5 px) on both ends;
  - sliced into four quarter-circle corners: SliceCenter 81, 80, 943, 81, with SliceHeight 161.
- **Result:** the binder's rule (SliceScale = drawn height / SliceHeight) keeps the caps exact half-circles the
  bar's height at any fill length (`ends_after.jpg`). The inner end is round too, under the marker.

## Verified

- **Templates:**
  - `MatchEnd/` tests: 151 passed, 0 failed;
  - full suite: 4111 passed, 1 failed, 90 skipped. The failure is `Maps/TidewaterPlaza > TestingMap validates`:
    that map's own geometry (z-fighting, a Cylinder), unrelated.
- **Layout:** `probe_top5_all.lua` (every part across cards) and `probe_top5_additions.lua` (helper D's: the awards,
  YOU tag, LOBBY, XP strip and feet points) at 11 sizes: no overlaps, nothing off screen.
  - The first try (panel top 4 px under the rank) overlapped the LOBBY button by 1 px with the 5th card's panel at
    16:9; it was lifted 6 px.
- **Renders:**

| File | What it shows |
|---|---|
| `meter_before.jpg` / `ends_before.jpg` | the meter before |
| `meter_after.jpg` / `ends_after.jpg` | the meter after |
| `top5_after.jpg` | the line-up with the template's sample texts |

- **Not playtested** this round.

## Roll back

- **Stats:** set each `PlaceN.Stats` Size / Position to its `WasSize` / `WasPosition` attributes.
- **Track:** delete `Bar.Track`.
- **Fills:** set each `Fill.Art` Image to its `WasImage` and SliceCenter to its `WasSliceCenter`.
