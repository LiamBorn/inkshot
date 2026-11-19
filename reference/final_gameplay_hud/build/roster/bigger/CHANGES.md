# Top 10: no glow / yellow, a little bigger, the real top 10 (2026-10-29)

Status: **BUILT + LIVE in WIP, checked on screen 2026-10-29 (23:29-23:42Z).** Only `Final.Roster`, its spec and the
template's `Screen.Top10` changed. `Final.Announce` and its spec were moved twice to make room, then put back exactly as
they were this morning (see "Tries").

## The request (the user, with a live capture of the row at match start)
> "Fix these things
> 1. Remove the glow around the player list to represent you the user as a player to show what your current position is
> & remove the yellow symbolizing how many kills you have, it should just be the regular color like everything else
> 2. Also make the Player List a little bit bigger & it should also show however many players are in the server (If
> there is more than 10 players then it should just show the top 10 players"

## What changed
- **No glow, no yellow.**
  - Your card has no gold glow under it (`YouGlow` hidden).
  - Your rank label is white like everyone else's. It was gold #FFDE36 since 10-21 (D7), and that was "the yellow".
  - The kill counts were never yellow: they are in the team ink, unchanged.
  - **Kept:** your card still breathes (x1.00 ↔ x1.05, 1.6 s). That's the "different animation" the user asked for on
    10-23 when the ▼ went. It's the only thing left that marks your card.
- **A little bigger: x1.15** (`Roster.Grow`; Scale 0.85 → 0.9775) about the cards' centre line, which stays at y 203.5.
  - A card is 100.3 → 115.3 design px, the 1st card 115.6 → 132.9.
  - The top moves 153.4 → 145.9 and stays under the Points splats. The bottom moves 253.7 → 261.2.
  - The trophy, labels and sprays scale with it.
- **However many players, at most the top 10.**
  - One card per player was already the rule: 8 players showed 8 cards.
  - What changed: below 10th you no longer take the 10th card (the 10-21 R5 rule). The row is the real top 10.
  - Phones: the real top 6 (it was the top 5 + you).
  - This reverses a 10-21 pick (D6 / R5), on the user's words "it should just show the top 10 players". It sits behind
    a switch.
- **Switches on `Screen.Top10`** (bake writes both false, read every frame):
  - `YouHighlight = true` brings back the glow and the yellow rank;
  - `YouOnLast = true` brings back the 10th card as you (with your real place, "13th").

## Code (bytes / (h*31+byte) mod 2^32)
| Script | Before | After |
|---|---|---|
| `…GameplayHUDNew.Final.Roster` | 64130 / 3298905133 | **66674 / 70161924** |
| `ServerStorage.Tests.Hud.FinalRoster.spec` | 40275 / 2534882736 | **45636 / 3071720391** |
| `…GameplayHUDNew.Final.Announce` | 98949 / 2587967966 | 98949 / 2587967966 (unchanged at the end) |
| `ServerStorage.Tests.Hud.FinalAnnounce.spec` | 80923 / 3617656225 | 80923 / 3617656225 (unchanged at the end) |

- Made by `tools/edit_roster.py` and `tools/edit_spec.py`: exact replacements on `before/`, docstrings list each change.
- Pushed with `push.json` → `push2.json`. Each had a dry run first; every line said "match, compiles".
- **Roster:**
  - a dated header paragraph;
  - `Roster.Grow` / `Scale` / `ShiftY`;
  - `YOU_HIGHLIGHT` / `YOU_ON_LAST`;
  - bake writes both attributes and bakes YouGlow hidden;
  - Step reads the switches and ranks with `KillBarModel.rank(list, nil, slots)`, then marks yours where it is (unless
    YouOnLast);
  - `stepGlow` hides unless YouHighlight; the rank is gold only with YouHighlight;
  - `Inspect().YouHighlight / YouOnLast`.
  - KillBarModel itself is untouched.
- **Spec:**
  - `rig(..., fresh)`: without `fresh` the rig turns both switches on, so the 10-21 / 10-23 cases keep testing the
    switches' old looks;
  - the frame's numbers for x1.15;
  - sizes read `* Roster.Scale`;
  - bake: both switches false, YouGlow hidden; the live template the same;
  - **new case** "(2026-10-29) shows the real top 10, one card per player, x1.15, no glow and a white rank for you;
    Top10's switches bring the old looks back": 16 players → ids 2-11 with no card for you (13th); phones the top 6;
    YouOnLast on/off; you at 4th: white, no glow, still breathing; YouHighlight on → glow + gold; 8 players → 8 cards,
    centred.

## Template (live `StarterGui.UI.GameplayHUDScreen.Screen.Top10`)
- Rebaked with `Roster.bake` from a fresh copy of the pushed module (`tools/rebake.lua`, one ChangeHistory recording).
  The old Top10 was removed first; its `Note` was kept, with a dated line added.
- The same rect (centre (960, 205), 1200 × 190, ZIndex 4, aspect 6.316), 29 parts, 0 anchors off 0.5.
- `YouHighlight = false`, `YouOnLast = false`, `YouGlow.Visible = false`.
- Template descendants 1,076 (unchanged).
- `Screen.Announce.LaneA`: rebaked twice during the tries, then back at **(0.50339, 0.29468)**, this morning's spot
  (`tools/rebake_lane.lua`). 25 parts, LaneB the same instance, Dots false.

## Tries (why the announcement bars didn't move in the end)
1. **Grow down, bars down 15 px** (`after_try1/`, `captures/try1_grow_down*.jpg`): the cards kept their top and grew
   15 px down, and lane A moved 15 px with them (A_TOP 253.25 → 268.25). A long second line ("xXNoodleXx TOOK 1ST!")
   then ran onto the tip of the sniper crosshair's top-right corner.
2. **Grow about the centre, bars down 7.5 px** (`after_try2/`, `captures/try2_grow_centre_lane_7p5.jpg`): still a 3 px
   touch on that corner.
3. **Grow about the centre, bars where they were (built):**
   - The card pictures have a transparent margin at the bottom, so the bars keep a clear gap (~10 px) under the bigger
     cards anyway.
   - A long second line ends just above the crosshair corner again (`captures/live_final.jpg`).
   - `tools/edit_announce.py` is try 2's edit, kept for the record only.

## Specs (Edit)
| Filter | Result |
|---|---|
| Hud/FinalRoster | 21 / 0 / 0 (20 + the new case) |
| Hud/FinalAnnounce | 29 / 0 / 0 |
| Hud/FinalHud | 6 / 0 / 0 |
| Hud/ | 600 / 0 / 3 (599 after the cleanup's stage 8a, + 1) |
| CrossPlatform/ | 92 / 0 / 1 |
| UIKit/ | 131 / 0 / 1 |

Hud/FinalRoster, Hud/FinalAnnounce and Hud/ were re-run after Announce went back. CrossPlatform/ and UIKit/ ran with the
roster change (Announce isn't in them).

## Live check (TDM on Tidewater Plaza, 8 players)
- **8 cards.** All 8 rank labels white (`ffffff`), including yours ("3rd" / "5th" on the two runs). The glow stayed
  hidden and both switches read false. Your card 81 px against the others' 77 at that moment: the breathe.
- **Two stacked bars** (the HUD's preview hook): "Double Splat" over "xXNoodleXx TOOK 1ST!".
  - The bars sit under the cards with a clear gap.
  - The long second line ends above the crosshair's corner ticks.
  - Captures: `captures/live_final.jpg`; `captures/before_after.jpg` puts the same crop of this morning's live
    capture (same framing) above it.
- Logs: HUD Errors 0; no script errors in the output (only the usual missing-asset warnings 203785492 / 81504106).

## Rollback
- **Looks only:** set `Screen.Top10.YouHighlight = true` (glow + yellow) and/or `YouOnLast = true` (you on the 10th card).
- **Everything:**
  1. Push `before/Roster.lua` and `before/FinalRoster.spec.lua`.
  2. Delete `Screen.Top10` and run `Roster.bake(screen)` with that module. That gives the x0.85 row with YouGlow shown
     under the 10th (the 10-23 bake).

## Not done
- A phone look (the top 6 on touch is covered by the spec, not seen on a device).
- A round with more than 10 players live: TDM servers fill to 8 here. The spec covers 16.
