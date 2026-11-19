# Kill feed: Fredoka font, starts higher (WIP place, 2026-10-08)

User request: "On the kill feed change the font to Fredoka. Also move the start of the kill feed up more".

Template only (`StarterGui.UI.GameplayHUDScreen.Screen.KillFeed`). GameplayScreen clones `KillFeed.Kill1` for every
row and steps the copies down from Kill1's place inside the KillFeed frame, by the Kill1 → Kill2 step (56 px). It
sets no fonts, so no script changed. Design px are 1920 × 1080.

| | Before | After |
|---|---|---|
| Names (Killer, Victim: `Text` and `Shadow`, in Kill1 / Kill2, 8 labels) | Montserrat Heavy Italic | **Fredoka One** (`rbxasset://fonts/families/FredokaOne.json`, Regular) |
| The feed's top (the newest pill) | y 206 | **y 96**, 13 px under ModeLabel ("CAPTURE THE FLAG", y 44–83, the same x) |
| A full feed (5 pills) | to y 478 | to y 368 |

- **Size:** the names are TextScaled inside their slots, as before. GameplayScreen still centres killer, gun and victim
  as one group.
- **Overlaps:** none for a full 5-pill feed against the mode label, top bar, kill bar, controls, weapon panel, key bar,
  minimap, kill banner, call-out, special pill and crosshair.
- **Kept:** the old font is in each label's `PrevFont` attribute, and the feed's old position is in `PrevPosition`.
  `DY` is updated, and `Note` is extended.
- **Re-apply:** `make_killfeed.lua` (Edit mode) refuses to run twice.
- **Not changed:** TouchLayout's `HUD_ZONES.KillFeed` describes the old compact HUD (Chat 14), not this designer feed.
  The touch controls sit in the bottom corners and the top left, clear of the feed at the top right.

## Verified

- **Tests:** Hud **193 passed**, 0 failed. CrossPlatform **80 passed**.
- **Editor preview:** `preview_template.jpg`, a non-Archivable copy of the template shown in the editor, then
  removed. It shows the design's sample data.
  - The two sample pills ("Liam", gun, "GamesChief08") are in Fredoka One, starting at y 96, right under "TEAM
    DEATHMATCH".
  - The white list in the middle ("fly / ban / code …") is not part of the HUD. It is another StarterGui item (likely
    the admin panel work).
- **Not seen in a live match yet:** the feed's rows there are runtime copies of Kill1, so they take the same font and
  place.
