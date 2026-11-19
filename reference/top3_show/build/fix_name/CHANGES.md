# Top 3 plate name overlap — fixed (2026-10-21)

User, after the live playtest: "Yes, fix the name overlap when each Top 3 plate pops in." The live captures showed
"3rdtsCopper" / "3rdriaLeaf" at R+15.0: for the first moments of each plate's pop-in the player name sat under the
place word.

## Cause
F4 slid the name in from the LEFT (`Beats.NameFrom = -22` design px) while it faded in (p 0.26 → 0.38). The gap
between the word and the name is 10 px (`TITLE_GAP`), so for about the first 70 ms of plate time the name was up to
12 px under the word: measured gaps −9.1 / −5.1 / −1.8 px at p 0.27 / 0.29 / 0.31. The word's own stamp was not the
cause (it is back to ~0.97× by then).

## Fix (`MatchHud.Screens.Top3Screen`)
- `NameFrom = 22`: the name slides in from the RIGHT, towards the word.
- Guard: the name's left edge never comes closer than `TITLE_GAP` to the word's current right edge, scaled by
  `max(word stamp scale, 1)`, whatever the beats or the time scale.
- Reduced motion unchanged (fade only). Rest position unchanged (word + 10 px + name, centred on x 170).
- PLAN.md §4 F4 says so (a dated change of the ★ pick "slides from −22 px", on the user's request).

## Scripts (gen_push.py, checksum-guarded, `push.json`; `before/` and `after/` are exact copies)
| Script | Before | After |
|---|---|---|
| `…UIController.MatchHud.Screens.Top3Screen` | 62622 / 2104324496 | **63021 / 1604910228** |
| `ServerStorage.Tests.MatchEnd.Top3Screen.spec` | 32457 / 3571407849 | **33696 / 848077880** (+1 case: from the right, never under the word, at 9 moments) |

Specs: `MatchEnd/Top3Screen` **33 / 0** (was 32), `MatchEnd` **269 / 0**.

## Verified
Layout dumps of the real binder before and after the push (`dump_before.lua` / `dump_after.lua`: a non-Archivable
StarterGui clone, the live round's names Liam / Zoe45 / itsCopper, the 3rd plate at p 0.27 / 0.29 / 0.31 / 0.34 /
0.45), redrawn with the game's pictures by `screen/render_layout.py`:

| p | 0.27 | 0.29 | 0.31 | 0.34 | 0.45 |
|---|---|---|---|---|---|
| gap before | −9.1 px | −5.1 px | −1.8 px | 2.0 px | 9.0 px |
| gap after | 30.7 px | 27.0 px | 23.7 px | 19.4 px | 11.1 px |

Sheet: `captures/name_popin_before_after.png`. Not re-checked in a live round (the HUD lead held the playtest lock);
the binder is the only code on that path.
