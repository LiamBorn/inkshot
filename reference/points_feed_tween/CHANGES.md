# Points feed: the reference video's entrance, and no clipping (WIP place, 2026-10-08)

## The request

> Look at the video reference and edit the animation/tween for when the side bar with the "+" side bar that comes up
> (See Image)
> 1. Also make sure this doesn't clip any other frame or button

- **The "+" side bar** is the points feed: `CombatTextScreen.Screen.PointsFeed`, "+10p Eliminated X" with "+5p
  Dominating!" etc. under it.
- **The image** shows two problems:
  - the bar overlapped "Settings K", which had moved there with GameplayPolishing2.0;
  - a long name ran off the screen's right edge.
- **The video** is `reference_video.mov`; its frames are in `frames/` (every 0.25 s) and `dense/` (every frame,
  3.40–4.45 s).

## The reference's entrance (3.68–4.36 s in the video)

- **Kill line:** it is there at once, at full size; nothing slams or scales.
  - The text decodes left to right in about 0.2 s. White letters follow a few dark, garbled ones, and the not-yet
    letters are not drawn.
  - A yellow flash sits on the number as it appears.
- **Bonus rows:** they pop in one after another, about 0.1 s after the line and then about 0.045 s apart, decoding
  the same way.
- **Number:** it counts up from the start, about 0.65 s to the total.

## What changed

**Entrance (`MatchHud.Screens.CombatTextScreen`):**

| | Before | Now |
|---|---|---|
| Kill line | slam: scale 1.7 → 1, 0.05–0.23 s | **decodes** left to right over `FeedReveal` 0.2 s: white letters, 3 dark letters flickering between two inks ahead of them, the rest not drawn |
| Splash | wiped in over 0.16 s | wipes in with the decode (0.2 s) |
| Number | — | **yellow flash** (255, 226, 64) fading to its colour over 0.18 s, plus a pop (1.35 → 1) |
| Bonus rows | dropped in from above, 0.12 s apart, after 0.22 s | **pop in** at `FeedRowStart` 0.1 s and then every `FeedRowGap` 0.045 s; each fades in over 0.05 s, decodes over `FeedRowReveal` 0.12 s, its number pops (1.3) |
| Count-up | after the rows (0.27 + 0.12 × rows), 0.55 s | **from the start** (0.04 s), `FeedCount` 0.6 s, ease-out; still a pop at the end |

- **Unchanged:** the hold and fade (3.4 s, 0.35 s), assists ("+3p Assisting") and the double-report guard.
- **Reduced motion:** everything shows at once.

**How the decode works.**
- The label's whole text stays laid out; only `MaxVisibleGraphemes` grows. The dark letters are RichText `<font
  color>` spans, and the Shadow label shows the same number of graphemes.
- So the scaled text never changes size while it decodes. Measured in Studio: 34 px with all 24 letters, 6 or 9
  visible; the 6-letter string alone would have been 40 px.
- Names are RichText-escaped.
- `Inspect()` reports the plain text (`FeedLabel`, `FeedBonus`) and adds `FeedReveal`, the drawn grapheme count, −1
  when done.

**No clipping (template + code).**
- `PointsFeed` moved from (1408..1886, 467..656) to **(1080..1558, 490..679)** at 1080p, size unchanged.
  - That is 20 px right of the crosshair box and under a full 5-pill kill feed (which ends at 478).
  - It is clear of Settings K (1718..1886, 502..548), the gun list (1564.., 657..), the key bar, the abilities and the
    top bar.
- **New attribute `MaxRight`:** how far right a label may grow, in feed widths from the feed's left edge.
  - The feed has 1.2 (x 1654). `BonusRow2` has its own 1.0, because it sits level with the gun list's top.
  - `fitLabel` caps the label's box there, and a longer text scales down instead.
  - The splash grows with the label, so it is capped too.
  - Each row's own `MaxRight` wins over the feed's; the code falls back to `CombatTextScreen.FeedMaxRight` 1.2.
- **Touch:** the feed's full reach is clear of every TouchLayout button at 844×390, 667×375 and 1024×768.

## Scripts and template

| Script | Before | After |
|---|---|---|
| `MatchHud.Screens.CombatTextScreen` | 2388117943 (the coin-drop session's assist edit) | 3040823975 |
| `Tests/Hud/HudScreens.spec` | 564320764 | 3338504036 |

- **Template:** `make_feed.lua` moved PointsFeed and set `MaxRight` (feed 1.2, BonusRow2 1.0) plus DX/DY/DW/DH and a
  Note.
- **`code/`:** `received/`, `*.before.lua`, `*.patch`, `patch_feed.py`, `patch_specs_feed.py`, and `push.lua` with
  `checksums.json`.

**Specs (HudScreens):**
- **The entrance:**
  - no FeedSlam;
  - halfway through the decode, some letters drawn with dark rich-text letters ahead, and the Shadow matching;
  - the yellow flash at the start;
  - row 1 hidden before `FeedRowStart` and in 0.05 s after it, row 2 still fading in just after its start;
  - the number past the splat's coins by the end of the decode;
  - all decoded, counted and back to white at the end;
  - reduced motion all at once.
- **The layout:** each row's reach is clear of the HUD's kill feed (5 pills), Settings, crosshair, gun list, key bar,
  abilities, top bar, roster and minimap, and inside the screen. A 40-letter name's label stops at MaxRight.

## Verified

- **Tests** (Studio drawing):
  - Hud: 171 passed, 0 failed, 3 skipped;
  - full suite: 3481 passed, 0 failed, 89 skipped.
- **Edit-mode preview** (`preview_feed.lua`, the HUD template under a driven CombatTextScreen copy, stepped clock),
  strip in `preview_entrance.jpg`:

| Frame | What it shows |
|---|---|
| `preview_t007.jpg` | "Eliminat" white with dark letters ahead; the splash half in; "+6p" still yellow |
| `preview_t015.jpg` | "Eliminated racerR" decoding; "+3p Hea…" decoding; "+5p Dom…" fading in |
| `preview_t080.jpg` | "+13p Eliminated racerRacer599", "+3p Headshot", "+5p Dominating!"; clear of Settings K and the gun list |

- **No playtest this round:** the entrance lasts 0.2 s, and Play-mode captures lag 5–8 s. The kill / assist path
  into the screen is unchanged.

## Roll back

- **Template:** set PointsFeed back to Position (0.8578, 0.5199) and remove the `MaxRight` attributes.
- **Code:** push `code/*.before.lua`, but only if the checksums still match the "After" column. Otherwise revert the
  hunks in `code/*.patch` by hand.
