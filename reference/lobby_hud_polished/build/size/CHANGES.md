# LobbyHUD size pass (2026-11-03) — bigger bar / SPAWN / party / leaderboard / top bar, leaderboard text centred

The request (with a screenshot of another Roblox lobby as the size reference): "Now do some fixes to the Lobby HUD.
Mainly its going to scaling some of the buttons & centering them to make it look more visible for players to see a bit
better … 1. Leaderboard (Make sure the writting within the leaderboard is centered because right now it isn't)
2. Spawn 3. Party 4. Bottom middle buttons Bar 5. Top Bar above the leaderboard. Just scale them to be a little bigger
and then we'll adjust from there. When scaling them make sure all text is in the middle, and it gets scaled up as well".

## What changed (LIVE in WIP)

**Leaderboard text not centred — the cause.** The row bars (`Players.Slot1–5.Bar`, `Players.YouBar`) are 9-slice
pictures whose `SliceCenter` covered the art's full height (rows 0..88 / 0..92: no top or bottom slice). Roblox drew
that art below its box at normal screen sizes: ~4 px low at 640 px tall (7 design px), so every name and number sat in
the top half of its bar. The texts themselves were on the bar's centre (−0.2 design px); zoomed in the bug almost
vanishes, which is why the import checks never saw it. First fix (morning): slice the top and bottom too
(`SliceCenter` 32,30,522,58 / 32,30,666,62) — centred, but the user then saw the slanted left ends "all creased"
(screenshot `crease/user_screenshot.webp`): Roblox snaps each slice to whole pixels, so the diagonal broke into steps
where the slices meet. **Final fix (`stretch_fix.lua`): the six bars are plain stretched pictures** (`ScaleType
Stretch`; the old one kept in `ScaleTypeBefore`). HudCorner scales the bars evenly (each bar, its slot and your white
bar keep the art's shape), so Stretch draws exactly the Figma art: one straight slant (1 px every 4 rows at the user's
870 px tall view, `crease/stretch_user_size.jpg`) and the text centred (0 to ±2.5 px, descenders). Slot 1's bar is
266 wide against the shared 271-wide art (Slot 5: 269): 1.8 % / 0.7 % narrower slant, not visible. HudCorner's
9-slice path stays (a working copy made 9-slice again keeps its spec).

**Sizes — switches on `StarterGui.UI.LobbyScreen`** (1 = the Figma size; change them in Studio's Attributes, a
running lobby re-lays at once):

| Attribute | Now | What grows | Anchored at |
|---|---|---|---|
| `HotbarSize` | 1.25 | the five-tab bar | the bottom centre |
| `SpawnSize` | 1.25 | SPAWN | its body's bottom, standing where the bar puts it |
| `PartySize` | 1.25 | your headshot + the "+" | its left edge, kept beside SPAWN |
| `PlayersSize` | 1.3 | the players list (leaderboard) | the top-right corner |
| `TopBarSize` | 1.25 | the gear / top bar AND the status line (region · ping · FPS · version), so it stays on the pill's centre line | the top-right corner |

Text is TextScaled inside every part, so it grows with its part and keeps its alignment (tab labels centred under the
icons, SPAWN centred in the blob, names left / wins centred under the trophy as in Figma).

Device rules: TV multiplies these by its 1.12; the FinalSettings UI Scale still applies on top (capped as before so the
coins never meet the bar). A phone keeps the bigger of its touch size and the switch, so phones are unchanged (bottom row
x1.5, list x2, top bar x2.4, status x1.5); a tablet's top bar takes 1.25 over its own 1.22. On narrow screens the bar
stops growing 12 px short of the coins (4:3: 1.24, 5:4: 1.12); SPAWN and the party sit above the coins row, so they
keep their size.

## Code (checksum = (h*31+byte) % 2^32)

| Script | Bytes | Checksum | Was | Change |
|---|---|---|---|---|
| `LobbyScreen.HudPolished` | 96778 | 3870232904 | 93214 / 3043230796 | `HudPolished.size()`, `SizeSwitches`, `SpawnPivot`; refit chains bar → SPAWN → party; bar cap vs the coins; scrim follows; UiScale cap counts HotbarSize; attribute listeners; `Inspect().Sizes` |
| `LobbyScreen.HudCorner` | 90606 | 3011693257 | 89013 / 1729457283 | `sizeSwitch()`; `lay.Base` = max(device factor, switch) x Factor; re-lays on PlayersSize / TopBarSize change (live, specs, previews); `Inspect().Sizes` |
| spec `Lobby/LobbyHudPolished` | 54200 | 2365262207 | 50567 / 3377864489 | working copy clears the size switches (Figma-size cases unchanged) + "size switches" case |
| spec `Lobby/LobbyHudCorner` | 45920 | 2981558133 | 42491 / 249211524 | same clearing + "size switches" + "the bars are stretched pictures" cases; the 9-slice SliceScale case runs on a copy made 9-slice |

Template (`template_fix.lua`, run once, one ChangeHistory recording): the five size attributes + `SizeNote`, the six
bars' `SliceCenter` (old value kept in each bar's `SliceCenterBefore` attribute). `stretch_fix.lua` then made the six bars
Stretch. `../import/template_v3.lua` now builds the same (19879 / 3928916660; was 19217 / 2281101096) and also sets the glow's `LayoutDecor` (the 11-02 open
item). Pushes: `push1.json`, `push2.json` (gen_push, checksum-first both ways, "match, compiles").

## Checks

- Edit preview of the live template (`tools/preview.lua`, fake 5-player list, PC 1464 x 640): captures in `captures/`
  (`before_*`, `after_*`). The status line's spacing reads each label's drawn width from the previous frame, so a
  preview that steps without drawing shows it overlapped; with frames drawn it is right (live play draws every frame).
- Layouts (Inspect): PC 16:9 sizes 1.25 / 1.25 / 1.25, corner 1.3 / 1.25 / 1.25; TV bar x1.40, list x1.46, list ends
  80 px above SPAWN; 4:3 tablet bar capped 1.242 (12.0 px from the coins); 5:4 bar 1.123; phone unchanged
  (1.5 / 2 / 2.4 / 1.5); UiScale 1.2 at 16:9: bar x1.5, 69 px from the coins. Top bar open + "News" pill: the list
  drops clear.
- Specs: `Lobby` 759 / 0 / 1 (27.9 s; 3 new cases) and `UIKit` 131 / 0 / 1 with the template fix applied. Before the
  spec update, `Lobby` showed 13 failures, all the Figma-size layout cases reading the live template's new 1.25 sizes:
  their working copy now clears the switches.
- After the Stretch fix (`push3.json`: the corner spec): `Lobby` 759 / 0 / 1, `UIKit` 131 / 0 / 1. Preview at the
  user's view size (x1.36 of 640): straight slants, text centred (`crease/creased_before_after.jpg`).
- **Live playtest** (03:5x UTC, shared `.playtest_lock` taken and released): the PlayerGui clone carries the five
  sizes; the lobby drew at the new sizes with "Liam 31" centred in the white bar and the status line spaced right
  (`captures/live_lobby_after.jpg`, `captures/before_after_live.jpg`); logs: nothing from LobbyScreen / HudPolished /
  HudCorner (the known `203785492` / `1739033` asset notes only). The join bundle card was closed through the
  DevBridge. Nothing spent.

## Undo

`stretch_undo.lua` (DRY first) puts the bars back to 9-slice; then `template_undo.lua` (DRY first): removes the five size attributes (the code falls back to 1 = the Figma size) and puts
each bar's `SliceCenter` back from `SliceCenterBefore`. The code needs no revert (at 1 it lays out exactly as before);
the old scripts are in `before/`.

## Not done / next

- Real gamepad / touch input and a live 2-player list are not re-checked here (the size pass changes no input code).
- The values are a first pass ("then we'll adjust from there"): change the attributes and the lobby re-lays live.

## Tabs light only on hover / a press (2026-11-03, later)

The user: "make it so that the bottom middle buttons only appear hovering when a player clicks on them or hovers over
the button they want to click. Right now the loadout just stays hovering". This reverses ★ D1 (LOADOUT lit at rest,
the user's 11-02 pick) at their request, behind the switch: the template's `LitRest` is now `"None"` (old value kept
in `LitRestBefore`; `lit_rest_undo.lua` or setting `LitRest = "Loadout"` brings D1 back).

- At rest no tab is lit: every icon in the dim look (27 %), grey labels, no splat (`litrest/rest_none.jpg`).
- Hover / pad focus: the tab rises and lights; the splat pops in AT that tab (0.18 s outBack, no glide from elsewhere),
  then glides between tabs as before while the pointer stays on the bar (`litrest/hover_gamemodes.jpg`).
- Off the bar: still lit 0.5 s (D1's delay), then the tab dims and the splat dries away (0.18 s inCubic).
- A click / tap lights its tab (M16 jump on touch) and dries away the same way; the full opening no longer lands the
  splat (nothing to land). `LitRest` "Loadout" / "Last" / "All" work as before.

| Script | Bytes | Checksum | Was | Change |
|---|---|---|---|---|
| `LobbyScreen.HudPolished` | 98727 | 4160525354 | 96778 / 3870232904 | `LitRest "None"`: `restTab()` may be nil, `S.LightOn` show value, `lightOff()`, pop-in in `lightTo()`, `HudPolished.LightPop`, `Inspect().Light.On` |
| spec `Lobby/LobbyHudPolished` | 56520 | 2024093590 | 54200 / 2365262207 | template switch `LitRest = "None"`; the working copy sets "Loadout" for the D1 cases; new "LitRest None" case |

Tests: `Lobby` 760 / 0 / 1 (the new case included; 124 s, Studio not in front). `UIKit` 130 / 1 / 1: `UiFxOoze`
"oozes while hovered" read 1.14 then 1.02 against > 1.15 on a re-run, the known real-time tween flake while Studio isn't
drawing (UiFx untouched; the same spec passed 131 / 0 in this pass's earlier UIKit run): re-run with Studio in front.
Edit preview: rest = no tab lit; hover GAMEMODES = raised + orange splat (`litrest/rest_vs_hover.jpg`).

Template: `lit_rest.lua` (one recording); `../import/template_v3.lua` builds it (19953 / 1362050663). Push: `push4.json`.

## Top bar a little bigger (2026-11-03, later)

The user: "make the Settings Button with all the buttons above the leaderboard just a little bit bigger". `TopBarSize`
1.25 -> 1.4 (`topbar_size.lua`; undo: `TopBarSize = 1.25`, remove `StatusSize`). 1.4 is about the most it can grow
before the gear reaches the leaderboard's header (12 design px apart at rest; 1.5 would leave 5). The status line kept
its size: new gui switch `StatusSize` (1.25 on the template; without it the line follows `TopBarSize` as before); the
row stays on the pill's centre line, 14 px off it, at any mix (HudCorner already handled a phone's 1.5 / 2.4 mix).
Preview (x1.8): `topbar/rest_1.4.jpg` (gear 1.4, list clear), `topbar/open_1.4.jpg` (open bar, "Daily Rewards" pill,
the list dropped clear: pill bottom 138.9 px, list top 150.8 px).

| Script | Bytes | Checksum | Was | Change |
|---|---|---|---|---|
| `LobbyScreen.HudCorner` | 90815 | 1992080821 | 90606 / 3011693257 | `StatusSize` switch (falls back to `TopBarSize`), listened to like the others; `Inspect().Sizes.Status` |
| spec `Lobby/LobbyHudCorner` | 46719 | 4272214415 | 45920 / 2981558133 | clears `StatusSize` too; the size case checks TopBar 1.4 + Status 1.25 links and the list drop |

Template builder: `../import/template_v3.lua` 20108 / 3647041129. Push: `push5.json`.
Tests: `Lobby` 760 / 0 / 1 (52.6 s).

## Top bar bigger again: 1.6 (2026-11-03, later)

The user, on the open top bar in a playtest: "Scale it to be a bit bigger". `TopBarSize` 1.4 -> 1.6
(`topbar_size2.lua`; undo `TopBarSize = 1.4`). At 1.6 the gear would reach the leaderboard's header, so HudCorner now
keeps the list's top 8 top bar px under the pill at rest (`PILL_CLEAR`; `lay.Rest`, players px): PC 1.6 / 1.3 pushes
the list 10.4 players px (13.5 design px) down; a name pill still drops it to its own clearance (`lay.Need` = the
larger). At the Figma sizes and at 1.4 the rest drop is 0 (unchanged); a phone's (2.4 / 2) gets 8.2 (it was 3 px
from the gear). Status line unchanged (`StatusSize` 1.25). Preview at the user's view size: `topbar/rest_1.6.jpg`
(gear bottom 81.2 px, list header 91.6 px), `topbar/open_1.6.jpg` ("Playtime Rewards" pill bottom 119.9 px, list
top 130.2 px).

| Script | Bytes | Checksum | Was | Change |
|---|---|---|---|---|
| `LobbyScreen.HudCorner` | 91466 | 2318478528 | 90815 / 1992080821 | `PILL_CLEAR`, `lay.Rest` (the list's rest drop), Need >= Rest, the drop returns to Rest (not 0) when a name pill hides; `Inspect().Players.Rest` |
| spec `Lobby/LobbyHudCorner` | 47628 | 2554787455 | 46719 / 4272214415 | new case: TopBarSize 1.6 pushes the list down 8 px under the pill at rest, the name pill drops it further, back to Rest after |

Template builder: `../import/template_v3.lua` 20142 / 1896243913. Push: `push6.json` (applied while Studio was back in
Edit after the user stopped their playtest).
Tests: `Lobby` 761 / 0 / 1 (85.5 s).

## Tabs visible at all times (2026-11-03, later)

The user (screenshot of the faded bar): "Make the bottom middle buttons visible at all times remove the transparency".
New gui switch `DimTabs` (HudPolished; unset / true = Figma's resting look, 27 % icons + grey #6C6D73 labels): the
template sets `false`, so resting icons are 100 % and labels #E8F4FF. Hover / focus / press still raise the tab, show its
shadow and pop its ink splat in (`LitRest = "None"` unchanged). `dim_tabs.lua`; undo `DimTabs = true`.
Preview: `litrest/dimtabs_false_rest.jpg`, `litrest/dimtabs_false_hover_shop.jpg`.

| Script | Bytes | Checksum | Was | Change |
|---|---|---|---|---|
| `LobbyScreen.HudPolished` | 99498 | 3125597986 | 98727 / 4160525354 | `DimTabs`: `restOpacity()` / `restLabel()` at bind and every frame |
| spec `Lobby/LobbyHudPolished` | 58022 | 532900377 | 56520 / 2024093590 | template switch `DimTabs = false`; the working copy sets true for the Figma-look cases; new "DimTabs false" case |

Template builder: `../import/template_v3.lua` 20257 / 2926653921. Push: `push7.json`. (Studio had been reopened: every
earlier change of this pass was checked still in the place first, by checksum and attribute.)
Tests: `Lobby` 762 / 0 / 1 (19.0 s).

## Leaderboard text a little bigger (2026-11-03, later)

The user: "Make the font in the leaderboard a little bit bigger". New gui switch `PlayersTextSize` (HudCorner; 1 = the
Figma text size inside the rows): the template sets 1.2. Names, wins and the "PLAYERS [n / max]" title grow x1.2 inside
their rows (the list keeps PlayersSize 1.3, the bars keep their size); names and wins grow about their row's centre line
(still centred), the title keeps its left edge, the wins column widens with it. `players_text.lua`; undo: remove
`PlayersTextSize`. Preview: `topbar/players_text_before_after.jpg`. Applied once the user stopped their playtest.

| Script | Bytes | Checksum | Was | Change |
|---|---|---|---|---|
| `LobbyScreen.HudCorner` | 91977 | 3980211340 | 91466 / 2318478528 | `lay.Text` (PlayersTextSize) on names / wins / title + the row strip; listened to; `Inspect().Text` |
| spec `Lobby/LobbyHudCorner` | 49166 | 1357126660 | 47628 / 2554787455 | clears PlayersTextSize; new case: x1.2 sizes, same centre lines, title left edge kept |

Template builder: `../import/template_v3.lua` 20368 / 3629575775. Push: `push8.json`.
Tests: `Lobby` 763 / 0 / 1 (19.5 s).

## Top bar 1.75 (2026-11-03, evening)

The user, in a playtest with the bar open: "Make the settings bar just a little bit bigger". `TopBarSize` 1.6 -> 1.75
(attribute only; `topbar_size3.lua`, undo `TopBarSize = 1.6`). Shown first on their running playtest's PlayerGui clone
(HudCorner re-lays on the attribute: the gear 8.3 px above the list header), then set on the template once Studio was
back in Edit. Preview: `topbar/open_1.75.jpg` ("See less" pill bottom 131.2 px, list top 142.4 px). Template builder:
`../import/template_v3.lua` 20383 / 3057306427. Tests: `Lobby` 763 / 0 / 1 (19.3 s).

## Top bar lined up with the leaderboard (2026-11-03, evening)

The user (screenshot): "Put the end of the Settings Bar aligned with the edge of the right side of the Leaderboard.
Just keep the same Y-Axis Position, just Change the X-Axis". In Figma the pill's right end and the PLAYERS header's right
edge are both at x 1841. In game they had drifted apart because both grow from the screen corner at different sizes
(top bar 1.75, list 1.3). New gui switch `TopBarAlign` (HudCorner): the template sets `"Leaderboard"`, so the top bar grows
from the leaderboard header's right edge (where the list's size puts it). Its right end, at rest and with the bar open,
stays in line with the header and the dark rows at any size mix, device or UI scale. Only x moves: the centre line keeps
its height. The status row follows the pill, still 14 px off it. Your white "you" row still sticks out past the edge, as
in Figma. `"Figma"` (or no attribute) puts it back in the corner layout. `align.lua`; undo `TopBarAlign = "Figma"`.

Measured on the Edit preview (1464 x 640): pill right 1382.1 -> 1403.1 px = header 1403.1 = rows 1403.1; pill centre
y 47.7 both times. At x3 zoom the gear's dark edge is at 1679 px, the rows' edge 1679, and the gear's top stays at
118. The "See more" pill stays on screen (right 1421 of 1464 at x1.6). Captures: `align/before_after.jpg`,
`align/hover_see_more.jpg`, `align/open.jpg`.

| Script | Bytes | Checksum | Was | Change |
|---|---|---|---|---|
| `LobbyScreen.HudCorner` | 94079 | 54016359 | 91977 / 3980211340 | `lay.Align` / `AlignX` (header's right edge, fallback `LB_RIGHT` 1841); `toPx("TopBar")` about that edge; status row via `designX`; listened to; `Inspect().Align`, `TopBar.PillRightPx`, `Players.RightPx` |
| spec `Lobby/LobbyHudCorner` | 52287 | 1491930980 | 49166 / 1357126660 | the working copy clears TopBarAlign (corner cases unchanged); new case: PC, PC 1366 x 768 at UI 1.2, TV, tablet, phone: right ends equal at rest and open, links, name pill on screen, "Figma" re-lays at the same height |

Template builder: `../import/template_v3.lua` 20533 / 3868998080. Push: `push9.json` (Studio had been reopened again:
HudCorner, HudPolished and the spec were checked against the local copies first).
Tests: `Lobby` 764 / 0 / 1 (24.3 s).
