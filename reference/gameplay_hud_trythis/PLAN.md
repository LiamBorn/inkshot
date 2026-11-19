# Trythis HUD motion plan (2026-10-19)

> "Create me a new plan for what to add to the Gameplay HUD (Make sure to add videos so i can see how this will look
> 1. The Figma frame is "Trythis" 2. Replace these things 1. TopBar 2. Map 3. Ink recharging 4. Kill Feed
> This plan that your creating is just consisting of 1. Animating, Tweening, and effects to the UI"

**Status:** built and live in WIP on 2026-10-19 (record: `build/lead/CHANGES.md`). The **weapon slots** (§7b, added the same evening) are plan only: nothing of them is built, and the live gun row is unchanged.

**Update, the same day:** the user added the new **Leading!** splat (`Group 499`) and the **key hints** (`Key Hints` 1075:2297) to the frame and asked for both in the plan. They are covered in §3 T4, §7 and D7 / D18-D21, and the video `trythis_buttons.mp4` is new.

**Second update, the same day:** the player list became team-ink **splat cards** with a kill count under each (each Player group's "Pink Jelly Splat", 57.4 px), and **Settings S** joined the key hints. Covered in §3 T1 / T5-T9, §7 H5b / H6, D4 / D5 / D19 and the new D22 (S is the walk-back key).

**Third update, the same evening:** the user added **WeaponSlots** (1098:2766) to the frame: a new gun row that replaces the live one. They asked for its look and motion in the plan (§7b W1-W9, D23-D30, video `trythis_weapons.mp4`).

**The frame:** Splatoon UI › InkShot › group **Trythis** `1059:1884` (1920 × 1080, at 4610, 5580 on 19 Oct evening). Until today it was named "Teleporting". It is the simplified Turf HUD look: Fredoka Bold, dark pills, flat two-tone team inks, no gloss.

Only the parts below are replaced. The HP bar, ability row, call-outs and the crosshair rig stay as they are live. The gun row was kept by the first build; §7b replaces it now.

| Part | Figma | What it holds |
|---|---|---|
| Top bar | `Top Bar` 1059:1902 + `Group 499` 1076:2354 | timer pill (2:14); team score pills (43 / 75); turf meter (pink and green halves, white centre tick); 10 + 10 **splat cards** (#1 next to the middle): a "Pink Jelly Splat" 57.4 px (rim + body in team-ink gradients, a dark 18.6 px well for the avatar), the rank (12.75 px) at its top left, an HP bar (34 × 6.1, radius 3.2) under it and the kill count (17 px) under that; the lime team's cards use the same layers in lime. **Leading!** is a pink jelly splat (236 × 191, turned 13°) with a black rim, three glosses, a droplet and "Leading!" in 35 px Fredoka, just outside the left score pill |
| Map | `Minimap` 1059:2000 | round map (232 px) with turf in team inks, blocks and walls; teammates as dots and an enemy diamond; you (arrow + view cone) in the middle; M key + MAP pill |
| Ink recharging | `Ink Arc` 1059:1993 | a curved bar just right of the crosshair, filled from the bottom in team ink with a light line inside |
| Key hints | `Key Hints` 1075:2297 | bottom right: "Settings" S · "Leaderbord" TAB · "Grenade" G · "Lobby" L, in Fredoka 25 #eee. 47 × 31 glass caps; the G cap is the light grey one, with a hidden "RB" behind it (the gamepad key). It replaces today's bar (Score TAB · Melee F · Emote B · Menu K) |
| Kill feed | `Kill 1`, `Kill 2`, `Special Ready` | slim 34 px strips, clear at the left and dark at the right, right edge at x 1890; killer · gun sketch · splat (in the killer's ink) · victim, in Barlow ExtraBold Italic; an event row "OKKO TIDAL SURGE READY" |
| Weapon slots | `WeaponSlots` 1098:2766 | bottom right, x 1338-1891, y 882-1016, right above the key hints. Three 100 px **gun cards**, 20 px apart, with the held one bigger: grey "GOLDEN" (1), green "GOLDEN" (2) and the held blue "PUMP SHOTGUN" (3). Each card has:<br>• a rarity-coloured face: light top, a diagonal lightning band, a darker bottom, a diamond pattern and a top shine;<br>• a gun render leaning out of the top;<br>• the title in Titan One, outlined in the tier's dark colour;<br>• a 25 px key badge (1 / 2 / 3) at the top-right corner.<br>The **held card** is a 125 px white frame (drop and inner shadow) holding a tilted panel: its top edge rises 12 px to the right and its sides lean in. **Left of the cards:** the held gun's name ("Assassin's Talon", Fredoka Bold 23.7) in its tier's gradient, with a black outline, a shadow and a blurred glow bar. There are five name states (Legendary gold, Epic pink-purple, Rare cyan-blue, Uncommon green, Common grey), the same set as today's gun name |

Live facts come from `code_map/MAP.md`. Studio was closed while it was written, so it reads local mirrors from 10-13 to 10-18; re-check its "Unverified" list before building.

## Videos (`videos/`)

| File | Length | Shows |
|---|---|---|
| `trythis_intro.mp4` | 8 s | match start: everything lands (Leading! splats in, the key hints rise in), then a burst of fire, then the first feed rows |
| `trythis_topbar.mp4` | 19 s | hits, a splat, scores, Leading! changing sides (and the feed stepping up and down), a rank change, a respawn, a tie, yellow then red clock (1.12× zoom) |
| `trythis_map.mp4` | 15.5 s | heading-up turning, enemies diving and surfacing, a teammate splatted, fresh ink, the flag, M open / close, a respawn (2.1× zoom) |
| `trythis_ink.mp4` | 16.5 s | shooting, top-up, full, low, empty, reload, squid tilt, fade out (3.4× zoom) |
| `trythis_feed.mp4` | 15 s | kills, event rows, your splat (gold), your elimination (red), the stack, rows leaving (1.9× zoom) |
| `trythis_match.mp4` | 22 s | everything together through a short fight (a grenade throw and refusal, a held TAB) and the last 10 s |
| `trythis_buttons.mp4` | 15.8 s | the key hints: rising in, TAB held, the G cooldown (4 s for the video, 10 s in game), a refused G, grenade ready, L refused in combat then allowed, Settings, the gamepad fold (2.4× zoom) |
| `trythis_weapons.mp4` | 17 s | the new weapon slots: the cards land, switching 1 → 2 → 3 → 1, a reload, a refused switch, a loadout change flipping a card to an Epic skin, the Legendary sheen, the gamepad badges (2.2× zoom) |

## 1. Your earlier picks this plan keeps

Checked against my notes before writing the plan (owner-picks rule):

- The live per-gun crosshair rig stays; only its gauge becomes the arc (10-16 D19 / D23).
- Team-ink bubbles while it refills (10-16 D24), and the squid tilt toward movement (10-12).
- No LOW INK / RELOADING text (10-12). The live NO INK and RELOAD words stay as they are today.
- A gold row for your splat and a red row for your elimination (10-16 D25), now in the strip shape, with the live colours.
- Leading! at the leading team's end, hidden on a tie (10-16).
- The HP bar at the size and spot you set on 10-18. The map sits on top of it.
- The clock turns yellow at 1:00 and red in the last 10 s, with the live ×1.22 kick (the same as today).
- No added slime anywhere: no droplets and no goo. This follows your 10-16 corrections, and the frame is flat by design.
- Reduce Motion stays ignored game-wide (10-12).

**What goes away because the request replaces it:**
- The Points splats, including the score splash you asked for on 10-16. The new score pills count up, punch and flash instead (D17 can bring a small splash back).
- The roster keeps splat cards (your design), smaller and 10 a side, now with kill counts under them.
- The Melee F and Emote B hints are not in the new bar; the keys keep working (D19). Menu K comes back as the Settings hint (D22).
- The tilted lime Leading! pill (`Group 479`) is replaced by the splat.

## 2. Motion rules for all four parts

- Positions move on critically damped springs: they settle with no wobble.
- A pop has one overshoot of at most ×1.3. UI moves take 0.12 to 0.45 s.
- Team inks are used everywhere, two-tone (ink plus a lighter line).
- Everything is frame-stepped in the binders, as the live HUD is today (no TweenService). Entrances play on match start and first deploy; feedback plays in real time.
- All sizes are design px at 1920 × 1080.

## 3. Top bar (T1-T9)

| # | Moment | Motion |
|---|---|---|
| T1 | Match start / first deploy (≈ 1.6 s) | **Timer pill** drops 120 px with outBack (0.45 s) while the clock icon turns once (0.6 s). **Score pills** slide in 160 px from outside (outBack, 0.4 s, +0.12 s). **Meter** opens from the middle (scaleX 0→1, 0.3 s, +0.18 s), and both fills flow out of the white tick to their split (0.4 s). **Cards** pop from #1 outward (0 → 1.18 → 1, 0.3 s each, 0.03 s apart, +0.55 s), and each HP bar fills just after its card. **Leading!** splats in last (T4, +0.95 s). |
| T2 | Clock | **Each second:** the last digit rolls up (out −34 px, in from +34 px, 0.2 s) and the clock hand ticks 6°. **Colour (live):** yellow #ffe240 from 1:00, red #ff4b4b from 0:10, with the live kick (×1.22 over 0.28 s at 1:00, 0:30 and 0:10…0:01). **Last 10 s (added):** the icon wobbles (±14°, 0.4 s) and a faint red flash shows inside the pill. |
| T3 | A team scores | The number counts up (0.4 s), the pill punches ×1.2 (0.32 s) and flashes white (0.25 s). The meter's split springs to the new share (≈ 0.5 s, no overshoot), and a white shine runs along the scoring team's fill to the split (0.45 s). The centre tick bumps ×1.3. |
| T4 | Leading! (the splat) | **In:** it splats on with the game's InkSplat Splat preset (×0.2 → 1.12 → 1 with a 24° turn, ≈ 0.7 s). Its droplet flicks out from the middle to its drawn spot (+0.18 s, 0.28 s, 0 → 1.25 → 1). **At rest:** it breathes like jelly (×1 ± 0.022, squashing one way while it stretches the other, every 2.4 s) and the droplet bobs 1.5 px. **Lead change:** the old badge dries away (shrinks 15 % and fades, 0.32 s) and the new leader's badge splats in 0.12 s later. **Sides (D7):** yours outside the left pill in pink, as drawn; theirs mirrored outside the right pill in lime (the text stays readable), the same shape and layers. The right badge would sit on the top two kill-feed rows, so the feed steps down 52 px on a spring while it shows (D7). **Tie:** it dries away and nothing comes back. |
| T5 | A player is hit | The card's well flashes white (0.12 s) and the card shakes ±2.2 px (0.16 s). The HP fill drops, and a pale trail holds 0.35 s, then drains at 1.3 bars/s (live). An enemy's bar shows their real HP only for 4 s after a hit, then reads full again (live rule, D6). |
| T6 | Splatted | The splat and avatar grey out over 0.2 s, after a 0.12 s beat. The card shrinks to ×0.86 and droops 7° (live): left for your team, right for the enemy. An X stamps in over the well (1.7 → 0.94 → 1, 0.2 s), and the rank dims to 55 %. The kill count stays. |
| T7 | Respawn | Colour comes back (0.25 s). The card pops 0.86 → 1.16 → 1 (0.35 s), one team-ink ring grows out of the well ×0.8 → ×1.45 and fades (0.4 s), and the HP refills. |
| T8 | Splat / rank change | A player who gets a splat punches ×1.12 (live) and their kill count pops ×1.35 (0.32 s). Cards slide to their new places on a spring (≈ 0.35 s), and the one moving up hops 7 px. |
| T9 | You | Your card's rank and kill count are yellow #ffe240 (as the live roster does, D4). |

## 4. Map (P1-P7)

| # | Moment | Motion |
|---|---|---|
| P1 | Match start | The circle springs in (×0.7 → 1.06 → 1, 0.4 s) while a clockwise sweep reveals the map (0.5 s). The M key and the MAP pill drop 26 px with outBack (+0.25 s / +0.3 s). |
| P2 | Moving and turning | Heading-up (D9): the map turns under you and scrolls with you, while your arrow and view cone stay fixed in the middle. The heading eases with a 0.12 s time constant. |
| P3 | Teammates | Dots glide between the 20 Hz updates. **Splatted:** the dot becomes an X (1.4 → 1, 0.2 s) and fades after 1.2 s. **Respawn:** the dot pops in (0 → 1.25 → 1) with a ring in your ink (0.6 s). |
| P4 | Enemies (D10) | Shown as today, as green diamonds. One that surfaces pings in (0 → 1.3 → 1, 0.25 s, plus a ring); one that dives fades out over 0.4 s. |
| P5 | Fresh ink | New paint flashes white for 0.45 s (live) and grows in from ×0.6 as it takes its team colour. |
| P6 | Flags (CTF, D11) | A flag beats every 1.2 s (×1.12). Off the circle, it rides the rim with a chevron pointing toward it. When taken: two ripples 0.18 s apart, a ×1.35 bump, and it changes to the taker's ink. |
| P7 | M (tap-latch / hold-peek, live) | The key sinks 3 px and presses (0.93 → 1.06 → 1). The circle flies toward the screen centre (×2.9, 0.28 s) and fades as the big map opens. On close it flies back with outBack (0.4 s). Super Jump marks keep their live pulse. |

## 5. Ink arc (I1-I7)

| # | Moment | Motion |
|---|---|---|
| I1 | Shooting | The fill follows the value (D12: today's gauge value, the magazine) from the bottom up, with a 35 ms lag. A pale "spent" ghost holds 0.18 s, then drains at 1.6/s, and is never more than 14 % above the fill. |
| I2 | Top-up | 0.5 s after the last shot, rounds come back one at a time (ReloadTime / Size each, live). A bright meniscus pulses on the fill's top end. Team-ink bubbles (~15/s, 1.6–3.4 px) rise 10–22 px off the arc's outer side and pop as small white rings (live look, D24). |
| I3 | Full | A white shine runs up the arc (0.3 s) and it pops ×1.1. It fades out 2 s later (0.45 s; the live TankIdle). It fades in over 0.18 s on the next use. |
| I4 | Low (≤ 25 %, at least one round) | The fill pulses toward red at 9 rad/s (live). No text. |
| I5 | Empty / refused | The arc shakes ±3.2 px (0.3 s) and the empty part flashes red twice (0.125 s steps). The live RELOAD / NO INK words stay as they are. |
| I6 | Reload | The fill rises to 82 % by the end of the reload, then tops off (live). Bubbles show while it rises, and it shines when full. |
| I7 | Squid form | The arc turns with the rig toward your movement (the live 20° tilt), around the crosshair centre. On a slot without a magazine, the arc shows the ink tank (live), with the same motion. |

## 6. Kill feed (K1-K6)

| # | Moment | Motion |
|---|---|---|
| K1 | New row (≈ 0.4 s) | The strip wipes in from the right edge (0.2 s). The killer name and gun slide 24 px (+0.06 s / +0.1 s). The splat icon pops (0 → 1.3 → 1 with a −40° turn, 0.26 s, +0.14 s), and the victim stamps in (1.35 → 1, 0.14 s, +0.2 s). One white shine crosses the row 0.12 s after it arrives (0.55 s, live). |
| K2 | Stack | The newest row is on top. Older rows step down 38.4 px on a spring with no overshoot. At most 5 rows; a sixth pushes the oldest out (live). |
| K3 | Leave | 8 s after it arrives (live), a row slides 44 px right and fades (0.3 s). |
| K4 | Your splat / your elimination | **Your splat:** gold strip (#ffe36b → #ffb31a) with dark #1d1230 names, a gold glow and a dark gun. **Your elimination:** red strip (#ff5d67 → #d41f35) with white names. Both pop ×1.08 at 0.2 s (live colours and pop, D25 kept). |
| K5 | Event rows (D15) | The same entrance, then the event words shimmer once (0.6 s). Examples: "OKKO TIDAL SLAM READY", "FROND TOOK YOUR FLAG". The frame's "TIDAL SURGE" isn't a special; the specials are Tidal Slam and Ink Tempest. |
| K6 | Map open | The feed hides while the big map is open (live, unchanged). |

## 7. Key hints (H1-H6), video `trythis_buttons.mp4`

| # | Moment | Motion |
|---|---|---|
| H1 | Match start | The three hints rise 24 px and fade in from the right (Lobby first, 0.06 s apart, 0.3 s each), just after the top bar. |
| H2 | A key is pressed | Its cap sinks 2.5 px in 0.04 s and springs back over 0.14 s (the live HudKeycaps feel). The label brightens to white and dips 1 px. |
| H3 | TAB held | The cap stays down and the label stays bright while the board is open (hold Tab, live). |
| H4 | G: the grenade | **Ready:** the light grey cap (as drawn). **Thrown:** the cap turns to glass and the light fills back up from the bottom over the 10 s cooldown (GrenadeLockedUntil, live); the "G" turns dark as the light passes it. **Ready again:** a white flash and a ×1.15 pop. **Pressed while cooling:** refused, so the cap shakes ±3 px (0.3 s) and flashes red, the same as the ability slot's refused press. |
| H5 | L: the lobby | One press leaves (live): the label pops ×1.12. Refused in combat (the live 5 s lock): the cap shakes and flashes red. The live refusal message stays as it is. |
| H5b | Settings | Its key opens Settings (the live open wipe plays): the cap sinks and the label pops ×1.12. The cap shows the live key K, because the frame's S is the walk-back key (D22). |
| H6 | Gamepad / keyboard | The hints with no pad button (Leaderboard and Lobby today) fold away (×0.6 and fade, 0.22 s). Settings and Grenade flip to their pad buttons (a 0.22 s vertical flip: the menu button, and the frame's hidden "RB") and slide right (308 px / 124 px) to stay right-aligned. Switching back reverses it. Touch: hidden, as today. |

## 7b. Weapon slots (W1-W9), video `trythis_weapons.mp4`

They replace today's gun row (GunSlots: dark 100 px plates, the held one 110 px, the 3D gun model, numbers above,
the name in its tier). What stays live:
- the slots are the loadout's three weapons;
- the gun is the real 3D model (WeaponIcon) with its skin;
- the held card keeps the row's right edge fixed while it grows, on the same critically damped spring;
- 1 / 2 / 3, the d-pad and RB / the wheel pick and cycle;
- on touch the row moves to the bottom centre and the badges and name hide.

**Look (as drawn):**
- **Cards:** 100 × 100, 20 px apart; the held card is the 125 px white frame with the tilted panel (its corners as drawn: top edge up 12 px to the right, the sides leaning in 4-7 px at the bottom).
- **The card face wears the gun's rarity (D23):**
  - Common grey and Uncommon green as cards 1 and 2;
  - Rare blue as card 3;
  - two new faces in the same layers: Epic purple (light #f1c4ff → #d991ff, bottom #c77dff → #7a1fe0, band #b65cff, title outline #5a1499) and Legendary gold (light #ffd76a → #ffa81f, bottom #ff9a1a → #c25400, band #ffcf3a, title outline #8a3f00; deep enough that a golden skin still stands out).
- **Title (D24):** the equipped skin's name ("GOLDEN"), or the gun's name when it has no skin ("PUMP SHOTGUN"). Titan One about 11 px, shrunk to fit its card.
- **Gun (D25):** the live 3D model posed like the render: leaning about 30°, poking 8 px out of the card's top.
- **Badge:** the key badge at the top-right corner shows the slot's key.

| # | Moment | Motion |
|---|---|---|
| W1 | Match start / first deploy (≈ 0.9 s, on the HUD's Weapons beat) | The cards rise 36 px and pop in from left to right (0 → 1.12 → 1, 0.28 s each, 0.07 s apart). The held card's white frame snaps on as it lands (×0.9 → 1.04 → 1). Each key badge pops in just after its card (0 → 1.2 → 1, +0.1 s). The name stamps in last (×1.5 → 1, 0.2 s) and its glow bar sweeps on from the left (0.3 s). |
| W2 | Switching guns (1 / 2 / 3, d-pad, RB, wheel) | **The new held card:** grows 100 → 125 on the live spring (≈ 0.2 s, no overshoot) plus one selection pop (×1.06, 0.25 s). Its square face cross-fades into the framed, tilted face in the first 0.12 s, and the frame unfolds from ×0.92. Its gun hops 6 px up and turns +8°, then settles (outBack, 0.3 s). A white shine sweeps across its panel (0.35 s). Its badge sinks 2 px and pops ×1.2 (0.25 s), as if pressed. **The old held card:** shrinks back to 100, and its frame folds away (×0.92 and fades, 0.12 s) as its face returns to the square. **The row:** keeps its right edge (live), and the cards slide on springs to make room. **The name:** the old name drops 8 px and fades (0.08 s), then the new one stamps in (×1.25 → 1, 0.18 s) in its tier's colours, and the glow bar sweeps in left to right (0.3 s). Fast cycling (wheel / RB) re-aims the springs mid-move without snapping. |
| W3 | Shooting | Nothing moves: the row stays calm while you fire (D29). The ink arc and the crosshair already react. |
| W4 | Reload (R / X, live) | A white fill runs along the held card's lightning band, left to right, over the live reload time, and the gun dips 3 px. When the reload ends, the band flashes white (0.2 s), the gun springs back and the card pops ×1.04. |
| W5 | Loadout change (a respawn with a new gun or skin in a slot) | The card flips on its vertical axis (scaleX 1 → 0 → 1, 0.3 s). At the half way point it shows the new gun, title and rarity face, then pops ×1.08. If it is the held slot, the name stamps again. |
| W6 | A refused switch (the game says no: e.g. mid-special or inspecting) | The pressed card shakes ±3 px (0.3 s) and flashes red (0.35 s), with the error sound: the same "refused" look as the ability slots and the G hint. |
| W7 | Respawn | The row lands again with the respawn reveal (the live Reland beat): W1 at 0.6× length, and no name stamp unless the held gun changed. |
| W8 | Rarity sheen (D28) | Epic and Legendary cards get a soft white sheen across the face every 3 s (0.6 s). The name's gradient drifts slowly along the text. Common, Uncommon and Rare stay still. |
| W9 | Gamepad / touch | **Gamepad:** each badge flips (the 0.22 s vertical flip of H6) to its d-pad arrow (◀ ▲ ▶ = slots 1-3, live InputConfig); RB still cycles. Back on the keyboard, they flip back to 1 / 2 / 3. **Touch (live):** the row sits at the bottom centre, the badges and name hide, and a tap on a card picks it. |

## 8. Decisions (★ = recommended and shown in the videos)

| # | Question | ★ Recommended | Other |
|---|---|---|---|
| D1 | What the turf meter shows | **A** Tug-of-war: the split is each team's share of the score (TDM splats / CTF captures); the white tick marks even | **B** Each half fills toward the middle by progress to the score limit (100 / 10). **C** Paint share from the paint grid (only if a turf mode comes back) |
| D2 | Sides | Your team on the left, in your ink (the live rule; the frame shows you on pink) | Pink always on the left |
| D3 | Roster size | Every player up to 10 a side, #1 next to the middle (a 5v5 shows 5) | Always 10 sockets, the empty ones dark |
| D4 | Marking you | Your rank and kill count in yellow (as today's roster) | A white ring around your well · nothing (as drawn) |
| D5 | In the wells | Real avatar headshots (as today's roster) | The Figma head glyph for everyone |
| D6 | Enemy HP | As today: real only for 4 s after they're hit, otherwise full | Always live |
| D7 | Leading! spot | Outside the leading team's score pill, mirrored (keeps your 10-16 pick). On their side the kill feed steps down 52 px while it shows, so they don't overlap | Only on your side as drawn, in the leader's ink · only when your team leads |
| D8 | Map placement | The circle sits right on top of your HP bar (57 px higher than the frame) | The frame's spot, and the HP bar moves right of it |
| D9 | Map orientation | **A** Heading-up, you in the middle (as drawn). It needs MinimapView pan / turn work, and a round CanvasGroup redrawing up to 3000 paint frames, so it ships with a switch and a playtest measurement | **B** North-up, you in the middle. **C** The whole map in the circle, as the card does today |
| D10 | Enemies on the map | As today (shown, hidden while swimming), drawn as green diamonds | Only when spotted |
| D11 | Flags on the map (CTF) | Add both flags (rim chevrons when off the circle, ripple when taken) | None, as today |
| D12 | What the arc shows | **A** What today's gauge shows: the magazine, topped up a round at a time from the tank (the tank on a slot without a magazine) | **B** Always the ink tank, Splatoon-style |
| D13 | Arc visibility | As today: in on use, out 2 s after full | Always shown |
| D14 | Feed entrance | Wipe plus staggered parts (shown) | Today's spring slide from the right |
| D15 | Event rows | Teammates' specials ready + CTF flag events | Flags only, or kills only |
| D16 | Feed font | Barlow ExtraBold Italic as drawn, if Roblox offers it (check at build), else FredokaOne | FredokaOne |
| D17 | Score splash | None on the pills (flat design) | A small ink splash behind a pill on each score (brings back part of your 10-16 Points splash) |
| D18 | The G cap | Shows the grenade's state: light = ready, glass refilling with light = cooling | All three caps plain glass, no state |
| D19 | Which hints | The four in the frame (Settings, Leaderboard, Grenade, Lobby); F and B keep working without a hint | Also show Melee F and Emote B |
| D20 | First label | Spell it "Leaderboard" in game (the frame says "Leaderbord") | Keep it as drawn |
| D21 | Gamepad | Fold the hints that have no pad button; Settings and G show their pad buttons | Hide the whole bar on gamepad |
| D22 | Settings key | Show the live key K (S moves you backward with WASD, so Settings can't be on S) | Use S as drawn: Settings would open whenever you walk backward, so walking back would need a new key (not recommended) |
| D23 | Card colour | The gun's rarity (ItemRarity, the same tier as its name): Common grey, Uncommon green, Rare blue (as drawn), Epic purple, Legendary gold (new, in the same layers) | A fixed colour per slot: grey / green / blue as drawn |
| D24 | Card title | The equipped skin's name ("GOLDEN"), else the gun's name ("PUMP SHOTGUN") | Always the gun's name · no title |
| D25 | The gun on the card | The live 3D model (with its skin), posed like the render: leaning, poking out of the top | 2D pictures, one per gun and skin (each new skin needs a render) |
| D26 | The held card | 125 px with the white frame and the drawn tilt. In Roblox the square and tilted faces are pictures in each tier's colours (UI can't skew), cross-faded on a switch | 125 px with no tilt (a plain bigger card, no pictures) · today's 110 px plate |
| D27 | Name on a switch | Stamps in with the glow sweep (W2) | Today's 0.15 s cross-fade |
| D28 | Rarity sheen | Epic and Legendary cards (and names) shimmer every 3 s | Every tier still |
| D29 | While shooting | The row stays still | A small kick of the held gun per shot |
| D30 | Slot 3 | As today: the loadout's third item (the utility; a gun when the loadout gives one, as the frame's shotgun) | — |

## 9. Build outline (only after you approve)

- **B0:** Re-check `code_map/MAP.md` in Studio (it was written from mirrors).
- **B1:** Import the four Figma groups into `StarterGui.UI.Drafts` with the figma-roblox-ui-import skill.
  - Most parts are native frames: pills, fills, strips and text.
  - Pictures only for the clock icon, the splat icon and the Leading! badge face.
  - Go live with the roblox-ui-go-live skill, with one switch per part.
- **B2 Top bar:** GameplayHUDNew binder.
  - `CardsPerTeam = 10` and new HudMotion keys for 20 cards.
  - The pills and the meter read `Store` team scores (and `Match.ScoreLimit` for D1 B).
  - The Points cards retire, and the Leading! spots move outside the pills.
- **B3 Map:** MinimapView becomes round and player-centred (plus heading-up for D9 A) inside the existing `MapClip` CanvasGroup.
  - Keep the part name `Minimap` (the touch MAP button, HudKeycaps and the map-open hiding all use it).
  - Measure the cost of the paint runs; add a `MapStyle` switch.
- **B4 Ink arc:** a new `drawGauge` in CrosshairRig behind a CrosshairConfig switch. It keeps `SetGauge(fraction, low, color)` and `SetGaugeAlpha`, so GameplayScreen needs no change. Update the CrosshairRig / HudPolish specs.
- **B5 Kill feed:** strip rows in GameplayScreen's feed (FeedLook), plus event rows through a new MatchHud hook (SpecialReady edges, CTF Notify banners). The gun stays a white Sketch ViewportFrame. The feed reads the right badge's state for the D7 step-down.
- **B5b Leading! and key hints:**
  - The splat is pictures: the body is split into grey shading plus a white gloss (the same method as the 10-16 roster splats), so it can wear either team's ink. The droplet is a separate picture, and the text is native.
  - The key bar's `BoardBtn` / `MeleeBtn` / `EmoteBtn` / `MenuBtn` become the three hints.
    - Caps stay `Keycap` parts, so HudKeycaps keeps sinking them (Settings = the live `Settings` action, K / gamepad Start).
    - The G cap reads `GrenadeLockedUntil`.
    - L's refusal comes from the live LeaveRules "InCombat" answer.
- **B7 Weapon slots (§7b), after approval:**
  - Import `WeaponSlots` with the figma-roblox-ui-import skill.
  - Pictures: each tier's square face and tilted held face (frame + panel), the diamond pattern and the band baked in.
  - Native parts: the title, the name tiers and the key badge (a light-glass picture with a native number).
  - The gun stays a WeaponIcon ViewportFrame, posed like the render.
  - GameplayHUDNew's gun-row step in a Trythis "Slots" mode: sizes 100 / 125 on the live spring with the right edge fixed, the face cross-fade, W2-W9.
  - W4 reads the live reload state (the one the arc's reload rise uses).
  - Switch: a `SlotStyle = "Cards"` attribute on the template's GunSlots; without it, today's plates.
- **B6:**
  - Specs for each part.
  - An Edit preview.
  - A playtest on TDM and CTF, 10v10 on TestingMap.
  - CHANGES.md, and a rollback per part.

## 10. Files

- `figma/trythis.png`: the frame as drawn, re-rendered after the splat-card and Settings update (`trythis_v1_…` / `trythis_v2_…` are the earlier renders). `figma/roster/card_{pink,green}.svg` are the card exports (`preview/art/card_*.svg` have the canvas rect removed). `figma/bg_export.png` is its background; `figma/leading/` holds the splat's layer SVGs.
- `preview/`: `record.html`, `stage.css`, `src/trythis.js` (the motion, at the frame's values), `src/leading.js` (the splat's paths and transforms), `src/kit.js` (curves), `src/xhair.js` (the live crosshair rig port), `art/`.
- `tools/record.mjs` (headless Chrome, port **9955**), `tools/render_videos.sh`, `tools/mp4` (AVFoundation encoder): run `tools/render_videos.sh [demo…]` to re-render.
- `videos/trythis_*.mp4` + `poster_*.jpg`; `shots/` holds check frames.
- `code_map/MAP.md`: the live code behind the four parts.
- `figma/weaponslots/`: `weaponslots_1x.png` (the group as drawn), `dl/weaponslots.svg` (the full SVG export; its first `<rect fill="#1E1E1E">` is the canvas), `dl/raw2.png` / `raw3.png` (the two gun renders), `dl/raw1.png` (the diamond tile). The preview builds the cards from these paths in `preview/src/weapons.js`.
