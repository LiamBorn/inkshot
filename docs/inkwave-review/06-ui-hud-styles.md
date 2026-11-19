> Part of the INKWAVE → Roblox review ([index](00-README.md) · [plan](../../PLAN.md)). Source: [jaydendavisnc/inkwave](https://github.com/jaydendavisnc/inkwave) @ `53b9aa3`; `file:line` references point into that repo (M0 puts a local copy in `reference/inkwave/`). Written by a review agent on 2026-09-29.

# INKWAVE: UI, HUD, menus and styles (rebuild spec)

**What I read:** every assigned file in full. That is `styles/ui.css` (2,649 lines, which `@import`s `hud.css`), `styles/hud.css` (949) and `src/ui/` (`menus` 3,975, `hud` 1,456, `menu-art` 1,049, `hud-boss` 524, `ui-icons` 371, `news` 288, `ui-util` 219, `diorama` 193, `boss-art` 163). I also checked `audio.js` for the UI sounds, `main.js` for how the HUD is wired, and `index.html`.

**Where the art comes from:** everything is procedural (inline SVG, CSS and canvas). The only bitmaps are:
- stage renders: `assets/stages/{tidewater,halyard,kelpline,cargo}-{day,dusk}[-sm].webp`
- two news heroes: `assets/news/{lobby,boss}.webp`

**Units:** all sizes are in **u**. Multiply by 16 to get px at 1600×900. Anything given in px is a fixed pixel size.

## 1. Architecture
- **Layers inside `#ui-root` (fixed, pointer-events none):**
  - `.iw-hud` z10: the hideable HUD.
  - `.iw-ui` z20: the menus. It holds the screen layer, the focus cursor (z50) and the ink-wipe canvas (z60).
  - `.iw-hud-over` z30: things that must survive hiding the HUD (intro line-up, judge, boss title card and endings).
  - Other z-orders: modal 40, ink bursts 45, toasts 55, What's New 60.
- **Screens:** 14 of them (`menus.js:29`): loading, title, main, mode, setup, loadout, locker, settings, howto, credits, pause, results, online, lobby.
  - They form a stack: `_go` pushes, Back pops and restores the remembered focus, and `show(null)` hides the menus in-match.
- **Transitions** (`menus.js:31-33`):
  - A full ink-pour wipe for context switches: loading>title, title>main, results>main, pause>main/title/online, online↔lobby, lobby>main, results>lobby, and START. The screen swap happens under the ink at 380 ms.
  - A light diagonal ink swipe for pushes between sub-screens.
  - A staggered pop-in for every element tagged `.iw-in`.
- **Menus always sit over the live 3D scene** (attract match, stage, or the "showcase" set with your squidkid on a pedestal or the lobby line-up). Each screen keeps a side clear for it.
  - Standard left scrim: rgba(12,9,22) at .74 → .5 at 36% → .08 at 60% → 0 at 70%, plus a bottom fade (`ui.css:91`).

## 2. Design system

### 2.1 Scale
- **Unit:** `--u: min(1vw, 1.7778vh)` is 1/100 of a 16:9 frame fitted inside the viewport (`ui.css:12`).
- **Text floors:**
  - `--fs-xs` max(11px, .8u)
  - `--fs-s` max(12px, .95u)
  - `--fs-m` max(13.5px, 1.1u)
  - `--fs-l` max(16px, 1.4u)
- **Width clamps** mix u and vw, for example setup `min(60u,62vw)`, settings `min(58u,64vw)`, modal `min(46u,90vw)`.
- **Exception:** the crosshair cluster, hit/kill markers, ink tank, sub-aim chip and turf pops are fixed px and do not scale with u.

### 2.2 Colour tokens
- **Structure:** ink/outline `--k #15121c`, cards `--k2 #1f1a2c`, `--k3 #2c2540`, muted text `#c3bdd6`, body text #fff.
- **Menu accents:** `--a #ff8a14` and `--b #2f5bff` are defaults. At runtime they come from `TEAM_PALETTES[0]` or the colourblind pair `#ffd21a/#2a52ff`. The other palettes (`config.js:8-16`) are #ff3f9e/#18d48c, #f2e312/#8a3cff, #10d2e6/#ff4150 and #a6f01a/#e02cd8.
- **Colour ramps:** every ink token gets a ramp from `colorVars(el,name,hex)` (`ui-util.js:121`):
  - `-dark` = 32% toward #120e1c
  - `-deep` = 62% toward #120e1c
  - `-light` = 45% toward #fff
  - `-ink` = #15121c if WCAG luminance > .36, else #fff
  - `-rgb` = the raw channels
  - Ramp names in use: a, b (menus); self, enemy (HUD); ta, tb, tw (results); tc (tags/rows); ja, jb, jw (judge); nc (news); mc (mode cards); boss, weak.
- **Status colours:**
  - danger #ff3d5e; live dot #ff4d6a
  - success #3ddc84 (text #7dffb0 / #6dffa8); worse stat #ff5a70 (text #ff8a9a)
  - gold #ffd54a (crowns, tags, MVP); NEW!/boss gold #ffd23f
  - high-vis lime `--hv #e3ff2e` (deep #5c6b00) = "act on this" on the online screens
- **Rank tiers:**

  | Tier | Name | Level | Colour |
  |---|---|---|---|
  | 0 | Fresh Recruit | 1 | #9fe8ff |
  | 1 | Turf Scrapper | 5 | #7dffb0 |
  | 2 | Ink Slinger | 10 | #ffd54a |
  | 3 | Splat Veteran | 20 | #ff8ad0 |
  | 4 | Tide Legend | 30 | #ffb14a |

- **Medal metals:**
  - gold #fff2a8 / #f2b22e / #9a5c08
  - silver #fff / #b9c3d8 / #5d6780
  - bronze #ffd3b0 / #d9824a / #7a3e18
- **Pad face buttons:** A #3fc46e, B #ff4f5a, X #3c8cff, Y #ffc31d.
- **Boss art:** shell #23706b/#174c4a/#3c9a90, rust #c2602c, carapace #a8283f/#6c1628/#dc4d61, claw #c5354c, belly #f1c9a6.

### 2.3 Typography
- **Fonts:** Titan One 400 for display text and every number (tabular-nums). Rubik 400–900 for body (default weight 500).
- **`.iw-display`** (`ui.css:40`):
  - Titan One with `-webkit-text-stroke .17em #15121c` painted under the fill, so the visible outline is about .085em.
  - Hard shadow `0 .085em 0 #15121c` plus a soft shadow `0 .16em .12em rgba(0,0,0,.28)`.
  - Other Titan text uses a stroke of .14–.22em with no shadow.
- **Labels:** Rubik 900, uppercase, letter-spacing .12–.3em, at xs size.
- **Display sizes:**
  - Logo: xl 11.5u, md 6.2u, sm 3.4u.
  - Screen titles: header 3.7u, pause 5u, results 6.6u.
  - Banners: GO! 13u, READY? 7u, TIME'S UP! 9u.
  - Countdowns: in-match 9u (12u at ≤3); lobby 12.5u.
  - Boss: title 6.6u, SUNK! 11u.
  - Buttons: 1.7–3.6u.

### 2.4 Surfaces and components
- **Glass panel** (`ui.css:99`):
  - 170° gradient rgba(38,31,58,.9) → rgba(18,14,30,.92), radius 1.5u.
  - Inset 2px rgba(255,255,255,.08) ring.
  - Hard drop `0 .45u 0 rgba(0,0,0,.38)` plus a soft `0 1.4u 3u .28`.
  - Backdrop blur 14px; a halftone dot layer (9px grid) masked to the top-left corner.
- **Button** (`ui.css:127-170`):
  - Base: bg rgba(20,16,32,.9), radius 1.2u, padding .9/1.6u, Titan 1.7u, white inset ring at .1, drop `0 .42u 0 rgba(0,0,0,.45)`, rotated by `--tilt`.
  - Focus effect: a 260%-wide organic ink blob (radius `43% 57% 51% 49% / 47% 42% 58% 53%`) scales in from the pointer or arrival side.
  - Variants:
    - `--menu`: 4.5u tall
    - `--xl`: 7.6u tall, 3.6u text
    - `--primary`: bg `--a`, ink text, white blob, 115° white stripes scrolling every 3s, shadow in a-deep
    - `--danger`: red blob
    - `--ghost`
    - `--small`: Rubik 800; armed state is red and shakes
    - `--online`: bg `--b`, drifting dots, LIVE pill
- **Sticker kit** (online, lobby, mode cards, news; `ui.css:1589-1613`):
  - Opaque, slightly rotated cards with `--stk` = a white .16u ring, then an ink .42u ring, then a hard ink offset shadow (.42u, .52u).
  - Textures:
    - dots, 10px grid
    - squid-school tile, 5.4u (white at 6% / black at 11%)
    - fractal-noise grain, 140px
    - stripes at −45°, 1.2/2.4u
  - Black "tape" labels: a torn clip-path strip with a coloured strip offset beneath it, Rubik 900 xs, rotated −2°.
- **Chips/stickers:** outline `0 0 0 2–3px #15121c` plus a hard `0 3px 0` drop, rotated 2–12°.
- **Input glyphs** (`ui-icons.js:228-262`):
  - Keycap: white → #ebe8f3 gradient, 2px ink outline, .2em ink base, bevel #c9c4d8, radius .5em.
  - Also pad face circles, bumper/trigger shapes, stick, View/Start/D-pad, and a mouse glyph with the pressed button in the accent colour.
  - Strings like `"Hold [SHIFT]"` and `{A}` render as glyphs.
  - `.is-pad` on the root swaps keyboard/mouse glyphs for pad glyphs everywhere.

### 2.5 Signature motifs and how they're drawn
- **Ink splat** (`splatShape`, `ui-util.js:159`):
  - 7–11 arms; 62% of arms get a neck → bulb → tip lobe; valleys at .8r; satellite droplets.
  - Built as a Catmull-Rom closed curve and seeded, so the same seed always gives the same shape.
  - Appears behind headers (−12°), titles, modals, selected tickets, VS, medals, banners, avatars and kill cards.
- **Blobs:** `blobPath` plus CSS organic radii (button flood blob, timer `46% 54% 50% 50% / 58% 52% 48% 42%`, toast icon, emote hub).
- **Drips:**
  - Each drip is a rounded-tongue path with scaleY .25 → 1 → .7 → .25 over 3.8–4.6s (`cubic-bezier(.5,0,.7,1)`), phase offset per drip.
  - The logo drops fall 140px.
- **Tilts:** cards and buttons sit at ±0.6–2.2°, stickers at 2–12°, and straighten to 0° on focus.
- **Overlays:** halftone, stripes and squid pattern. Glare sweeps are linear white bands translated across: hero every 7.5s, medal 3.4s, XP glint 3.2s.
- **Shapes via clip-path/mask:** torn tape, callout ribbon `polygon(4% 12%,100% 0,96% 88%,0 100%)`, notched room-code ticket (radial mask at 62% height).
- **DOM ink burst** (`inkBurst`, `menu-art.js:209`) fires on every confirm:
  - a splat pops (.15 → 1.08 → 1.25, −40° → 10°, fade .75s)
  - an optional ring
  - 12 droplets on `cubic-bezier(.2,.75,.35,1)` with 1.6u gravity
- **Ink wipe** (canvas, `menu-art.js:257-518`):
  - Two sheets (b behind a) pour down with wavy edges (three summed sines), drip "tongues" with bulbs, 30 flung droplets, splats landing ahead, and a 13% dot pattern.
  - Full cover at 380 ms, solid until 500 ms, then the sheets slide off by 1000 ms leaving streaks and residue.
  - A squid emblem pops mid-screen (scale .4 → 1.12 → 1, ring burst).
  - Light variant: a 520 ms diagonal band. Reduced motion: a 900 ms fade.
- **Hover 3D:** perspective tilt of 3–14° toward the pointer, art pans ±4–6%, and a radial ink highlight and glare follow the pointer (`menus.js:530`).

### 2.6 Motion
- **Easing tokens:**

  | Token | cubic-bezier | Equivalent |
  |---|---|---|
  | `--spring` | (.34,1.56,.64,1) | easeOutBack |
  | `--spring2` | (.26,1.9,.5,1) | bigger overshoot |
  | `--out` | (.22,1,.36,1) | easeOutQuint |
  | `--in` | (.6,0,.8,.25) | accelerate in |

- **Entrances** (`.iw-in`): .6s spring, delay 40 ms + 38 ms × DOM index. Variants:
  - up: from +3.2u, scale .94
  - down: from −2.6u
  - left: from −7u, scale .9
  - right: from +7u
  - pop: from scale .55
  - logo: from scale .25, −14°, .9s spring2
  - A leaving screen runs .28s `--in` to x ∓4u, scale .985, fade.
- **Focus cursor:** one ring that springs x/y/w/h (k560, c34, so ω≈23.7 rad/s, ζ≈.72) to the target rect plus 7px padding.
  - Style: radius = element radius + 7; 3px white border, 3px ink, 6px accent at .6 and a 1.8u glow; pulses every 1.3s.
  - Tilting cards draw their own white/ink/accent rings instead.
  - On the online screens it becomes a lime ring with ink dripping off it.
- **Focus, press and edge feedback:**
  - Button focus: blob floods in .55s `--out`, text flips to the ink colour, tilt → 0, x +.7u, scale 1.045, icon −8° ×1.12, over .42s spring.
  - Press: from .93 and +.25u back to rest over .32s.
  - No neighbour in that direction: a .3s nudge of .5u, or a ±4px shake.
  - Pick: .92 → 1.06 over .5s.
- **Controls:**
  - Segmented highlight slides .45s spring with a squish (1.08 × .82).
  - Tab pill .45s.
  - Toggle knob .45s spring2 plus an ink flash.
  - Slider knob .2s; value text bumps to 1.22.
- **JS springs:** menu default k260 c20; map morph k190 c21; tank slosh k90 c7.5.
- **Reduced motion:** loops off, entrances at .2s, wipe becomes a fade.

### 2.7 UI sounds
All are procedural WebAudio (`audio.js:424-467, 1058-1199`) and rate-limited per name.

| Sound | Character |
|---|---|
| ui_hover | 1.9 → 1.45 kHz blip, 50 ms |
| ui_click | 380 → 1150 Hz chirp |
| ui_confirm | two notes up, C6 → G6, 75 ms apart |
| ui_back | G5 → C5 |
| ui_toggle | square 640 → 540 Hz tick |
| ui_slider | 2.6 kHz, 22 ms |
| ui_error | double 155/163 Hz square buzz |

Also used by the UI: splat_small/big (squelch), squid_in/out (day/dusk flip), xp_tick, level_up (bell arpeggio), special_ready, countdown_tick (880 Hz), go_horn, judge_drumroll (3s snare crescendo), judge_reveal.

## 3. Navigation (`menus.js:245-697`)
- **Keyboard:** arrows/WASD move, Enter/Space accept, Esc/Backspace back, Q/E/PgUp/PgDn/Tab switch tabs, R = alt.
- **Pad:** the engine calls `nav()` (A, B, LB/RB, X, D-pad/stick). The last device used toggles `is-pad`.
- **Spatial nav:**
  - A candidate must lie at least 30% of the smaller element's size in the pressed direction.
  - Score = primary distance + 3 × orthogonal gap + .15 × cross-axis offset; lowest wins.
  - Main and pause wrap vertically.
  - Explicit focus graphs exist for mode, setup, online and lobby.
- **Rows with controls:** left/right adjusts the control instead of moving focus.
- **Mouse:** hover focuses the element (if the pointer moved in the last 150 ms); click = accept.
- **Guards:** Back is ignored for 200 ms after a screen opens. The title screen accepts any key.

## 4. Screens
All sub-screens share a header at 3.4u, 2.2u: a back pill `[Esc|B]` plus a 3.7u title on a splat (−12°) and a subtitle. A prompt legend pill sits bottom-right at 2.6u, 1.9u.

**Loading**
- No 3D. Background radial #2b2050 → #161029 → #0b0814, plus six blurred a/b blobs floating on a 14s cycle.
- Centre: md logo; progress bar 34 × 2.3u (track #0d0a18, 3px white + 6px ink rings, fill in `--a` with .7s moving stripes); percentage in Titan.
- Bottom: tip card with a blue "TIP" sticker; tips rotate every 4.8s.

**Title**
- Over the live arena.
- xl logo at 40%:
  - letters rotated −7/4/−3/6/−5/3/−6°, bobbing on a 3.4s cycle
  - a b-colour splat offset under the a splat, with 4 drips
  - "TURF RIOT" on a b tag at −3°
- "PRESS ANY KEY/BUTTON" at 2.5u, pulsing (1.5s).
- On press: shock ring and logo squash, then a full wipe to Main after 200 ms.

**Main**
- Menu column at left 3.8u, centred at 53.5%, 30u wide:
  - PLAY: xl primary, subtitle "Turf War · Boss Battle"
  - ONLINE: b colour, 5.3u tall, with a LIVE pill (pulsing red dot)
  - LOADOUT (icon = current weapon), LOCKER, SETTINGS, HOW TO PLAY, CREDITS: 3.85u tall
  - tilts −2.2/1.3/1.4/−1.1/1.6/−1.3/1.1°
- A description line under the stack swaps with focus.
- Right column (27u wide):
  - profile panel: 3D head portrait in a splat, name, rank emblem and name, LV chip, XP bar with glint, WINS / MATCHES / NEXT RANK tiles
  - CURRENT LOADOUT card: weapon plus sub and special chips
- What's New appears once per update.

**Mode (Play)**
- Blurred stage art behind.
- Two sticker cards, each 37 × 34.5u, gap 4.2u, tilted ±1.4°. Each card has:
  - art on the top 61%: squids facing off "VS" for Turf, the boss side view stomping for Boss
  - kicker (CLASSIC / CO-OP); PUBLIC BETA badge on Boss
  - a name tape in the mode colour
  - blurb and chips (4 V 4 · 3 MIN · VS BOTS / SQUAD OF 8 · 4 MIN · 1 BOSS); NEW! sticker on Boss
- Focus lifts the card 1u, scales it 1.035 and adds a glow ring.

**Setup (stage select)**
- Background: the selected render, blurred and graded; dusk turns the scrim purple.
- Left rail (24.6u):
  - STAGES list of tickets, 7.1u each: number disc, name, sun/moon badge. Unselected tickets are desaturated. The selected ticket gets an a-colour ring, shifts .8u right, shows a splat behind it and an arrow nudging toward the hero.
  - Panel: BOT SKILL (DIFFICULTY in Boss) segmented control with pips, plus a description; MATCH LENGTH (90 SEC / 3 MIN; Boss 3/4/5 MIN).
- Hero panel (left 32u to right 3.4u, top 10.6u, 30.4u tall, rotated −.7°):
  - render with a slow Ken-Burns zoom, sun glow or dusk stars, glare, "STAGE 01/04" tag
  - LAYOUT sticker (top-down map card)
  - stage name popping in letter by letter on black torn tape, plus blurb; drips below
  - Boss variant adds a boss tag.
- DAY/DUSK switch, top-right of the hero:
  - 17.5 × 4.1u pill with a day sky (#7fdcff → #36a6ef, clouds) or dusk sky (#2a1f66 → #8a3f9a → #ff8f5c, stars).
  - The thumb carries a sun that sets and a moon that rises.
  - Controls: Q/E, LB/RB, or ←/→ on a ticket.
- Changing stage: three splat-shaped clip layers grow from the ticket side over .6s. Changing time: a wavy ink sweep over .66s.
- Footer: WEAPON chip, SQUIDKID chip, and START! (25 × 5.8u, sub "Stage · DAY · Normal · 3 MIN", charge bar, green READY chip at 1.55s, ››› chevrons). Launching plays bursts and a wipe.

**Loadout**
- Grid of weapon cards: 4 columns (5 if more than 8 weapons).
  - Cards are 10.6u tall: icon, name, class. Equipped cards show a splat and a check.
  - A pulsing yellow NEW! sticker marks unseen weapons.
- Detail panel:
  - EQUIPPED badge, or "vs X" when comparing.
  - Five stat bars (Range, Damage, Fire rate, Mobility, Ink coverage) with 10% ticks. A white ghost shows the equipped weapon's value; the bar goes green when better and red when worse; there's a 0–100 count-up and a ±delta.
  - SUB (Splat Bomb, 70% ink) and SPECIAL (with a cost chip).
- SQUIDKID chip top-right.

**Locker**
- Tabs: SQUIDKIDS, HAIR, FACE, OUTFIT (Q/E).
- Tile grid, fixed height 23.2u:
  - presets: 5 columns
  - tentacles and headgear: 8 columns
  - eyes, brows, skin: 10 columns (round swatches)
  - outfits: 6 columns
  - Every tile is a live 3D portrait of your kid wearing that option.
- Info strip: option name, WEARING chip, "n of N".
- Footer: SHUFFLE (R), "Saves automatically", DONE.
- Right side: the 3D kid on a pedestal, an editable name tag top-right, look chips, and a "DRAG TO SPIN" hint.

**Settings**
- Panel (min(58u, 64vw)) plus a live-preview card to its right (30.5u, 16:9 stage).
- Options by tab:
  - **Controls:** mouse sensitivity (.2–3×), controller sensitivity (.2–3×), invert vertical look, aim assist for controller (0–100%), aim assist for mouse, and a Controls reference link to How to Play.
  - **Video:** quality (Low / Med / High / Ultra), FOV 65–100°, shadows, bloom, FPS counter.
  - **Audio:** master, music, SFX.
  - **Gameplay:** camera shake, vibration, colourblind inks, minimap, default bot skill, default match length.
- Controls: rows 4.3u; sliders show a default tick and accelerate up to ×4 on held keys; toggle pill 7.6 × 3.1u.
- Footer: RESET (press twice within 2.6s) and "Saved!".
- Previews, one per setting:
  - look-speed pan; invert
  - FOV wedge counting squidkids in view
  - quality ladder; shadows; bloom
  - HUD mocks for FPS and minimap
  - shake; 18-bar audio meter
  - aim-assist sweep; rumble; palette pairs; bot trio; match-length stopwatch

**How to Play**
- Four tilted rule cards: Ink the turf, Swim to refill, Avoid enemy ink, Climb inked walls.
- Controls panel with a Keyboard & Mouse / Controller switch:
  - Move: WASD / LS
  - Aim: mouse / RS
  - Fire: LMB / RT
  - Swim (hold): Shift / LT
  - Jump: Space / A
  - Bomb (hold): RMB or E / RB
  - Special: F or Q / Y
  - Map (hold): Tab / View
  - Pause: Esc / Start

**Credits**
- Masked auto-scroll at 42 px/s (hold Enter for 260).
- Includes the bot cast and ends on "STAY FRESH!".

**Pause**
- Blurred dim over the match.
- Left: PAUSED (online: MENU plus a "MATCH STILL ON" chip), then RESUME, SETTINGS, HOW TO PLAY, QUIT (confirm modal).
- Right panel (47u): ring clock (red at ≤60s), your stats (turf, splats, splatted, special %), both rosters with dead/respawn/special states, and quick controls. Refreshes every .25s.

**Modal**
- Card 46u, colour k2, 3px white + 7px ink rings, splat on top.
- Online version: halftone dim and a stamped sticker.

**Results**
- The first 2.3s is the podium moment in 3D; then the board slides up from 34u below.
- Head:
  - VICTORY!/DEFEAT at 6.6u over a spinning winner-ink splat
  - stage pill
  - tags: PHOTO FINISH (margin < 3%), LANDSLIDE (≥ 20%)
  - YOUR MEDALS: up to 4 stamped metal medals for MVP, TURF KING, TOP SPLATTER, TOP INKER, UNTOUCHABLE, SURVIVOR, PURE PAINTER
- Timeline:
  - coverage bar: 2.2u, fills .45–1.35s, lands with a squash and a crown
  - row count-ups start at .8s, +.13s per rank
  - award badges from 2.05s
  - medals every .5s
  - XP bar: at least 300 XP/s, with a .75s pause and a LEVEL UP! sticker per level
  - The first accept press skips to the end.
- Buttons: REMATCH and MAIN MENU. Online: a 12s "BACK TO THE ROOM" ring pill, TO THE ROOM for the host (lime), LEAVE ROOM.
- Boss version:
  - HP panel: the boss HP drains, notches at 66% and 33%, a clear-time clock, and a SUNK! or ESCAPED stamp.
  - The squad is ranked by damage in two tables of four.

**Online hub**
- Left column:
  - CREATE A ROOM: b-colour striped sticker, "YOU HOST" tape, GO! box that goes lime and wobbles, lime drips.
  - JOIN A ROOM:
    - five code tiles, 7.6u tall, Titan 4.6u; empty tiles are dashed, filled tiles are white and tilted with a hard shadow, and the caret tile is lime and raised
    - pad input: ↑/↓ cycles letters
    - auto-join 320 ms after the 5th character
    - red error stickers: ROOM NOT FOUND, IS FULL, MATCH IN PROGRESS, CAN'T CONNECT, CONNECTION LOST
  - Three step stickers explaining the flow.
- Right side:
  - "YOUR SPLASHTAG": banner in one of 7 seeded patterns; generated title (e.g. "Fresh Squidkid"); editable name; #1000–9999; lime LV sticker.
  - WEAPON and LOOK tickets; the 3D kid.
- Code alphabet `BCEFGHJKLMNPQRTUVXYZ23456789`. Typing a code character anywhere on the screen starts code entry.

**Lobby**
- Centre: a 3D line-up of 8 kids.
- Top-left:
  - LEAVE pill
  - notched room-code ticket with 5 white tiles
  - COPY [C] shows a "COPIED!" sticker
- Top-right status sticker: count n/8, squid pips per team (grey = empty, BOT, green ready dot), VS, status text. Boss mode: 8 squad pips vs the boss emblem.
- Left rail (host edits; guests see it dimmed, with lime flashes and toasts on changes):
  - MODE switch
  - STAGE ticket (◀▶, "ONLINE ONLY · NO BOTS" sticker)
  - TIME + LENGTH
  - INK palette
  - FILL WITH BOTS
  - BOT SKILL
- Nameplates (projected, overlap-resolved, scaled .6–1.25 with depth):
  - team-ink splashtag with weapon disc
  - host crown
  - YOU tag with lime ring and arrow
  - READY! stamp
  - 3-bar ping
  - emote bubble (1.9s)
  - empty slots: dashed "OPEN" or "BOT"
- Bottom ink band (13u, gooey edge) holds:
  - WEAPON (opens a loadout drawer)
  - LOOK
  - TEAM (ALPHA / AUTO / BRAVO)
  - EMOTE (1–4; pad opens a 4-way wheel BOOYAH!/HEY!/DANCE/FLEX; 1.3s cooldown)
  - READY? (lime, 23 × 5.2u, breathing) or START! for the host (grey until startable)
- Launch countdown: 3 at .35s, 2 at 1.2s, 1 at 2.05s, GO! at 2.9s. The UI clears and the kids super-jump out.

**What's New**
- Shown once. A splat-clip ink reveal, then an 88u sticker card:
  - taped hero render with a NEW! stamp or "BOSS BATTLE · PUBLIC BETA" tape
  - title words slam in; 3 bullet rows
  - CONTINUE / Skip, then TRY IT / LATER
  - page dots; 34 confetti pieces
- Closing drains the splat back into the card. On portrait (≤ 5:4) the card stacks.

## 5. In-match HUD (`hud.js`, `hud.css`)

**Layout**

| Element | Position |
|---|---|
| Roster + timer | top centre, 1.1u |
| Special orb | top-right, 2.2u / 1.3u, 7.8u |
| Turf pill | top 10.3u (drops 2.9u when READY shows) |
| Feed | top 15.2u, right |
| Minimap | bottom-left, 14.5u, 2.2u margins |
| Prompt | bottom 2.6u |
| Kill cards | bottom 2.2u |
| Callouts | 27% |
| Banners | 40% |
| Countdown | 30% |

The HUD entrance drops the top bar 6u and pops the orb, turf and crosshair.

**Roster**
- Squid-head badges (3.6u): 7-unit ink stroke, team fill with a 3px white stroke, weapon icon inside; the enemy side is mirrored.
- Dead state:
  - grey #4a4458 with a white X
  - respawn number chip
  - white clock ring filling over the respawn time
  - death pop (1.4× −14° → .92 → 1, 420 ms)
- Special ready: spinning conic sparkle, glow and bob.
- Self: a white caret below the badge.

**Timer**
- Ink blob 9.6 × 4.7u with 3px white + 6px ink rings and a drip; Titan 2.75u.
- At ≤60s: #3a1a4f with #ffe27a text.
- At ≤10s: #c8173a with a pulsing glow, plus a 1.3×, −4° bump every second.

**Special gauge**
- Blob orb with two scrolling wave layers rising (.35s spring), bubbles, rim and icon, plus a "NN%" readout.
- Gain: pulse to 1.08.
- READY: pop (1.35×, −10°), ring shockwave, 12 rays, glow, and a "READY! [F]" pill. Active: the dashed rim spins.

**Turf counter**
- Count-up pill, plus "+Np" pops beside the crosshair (17px; 22px and brighter at ≥25).

**Crosshairs (px, per weapon)**
- Shooter: dot, ring r15, 4 spread ticks.
- Blaster: dashed ring r23 plus r9, scaled by spread.
- Roller: wide brackets.
- Charger: side bars closing in, a charge arc r25 in self-light, notches; turns white and flashes when full.
- Dualies: twin rings that kick per shot, and a lock diamond after a dodge roll.
- Slosher: an arch that lifts per heave.
- Splatling: an 8-segment spin-up ring.
- States: on an enemy → enemy colour at 1.14×; out of range → 42% opacity, dashed; spawn shield → dashed spinning ring (100px).

**Hit and kill markers**
- Hit: 4 ticks flying out over .24s. Scale = clamp(.8 + dmg/90) × (1 + .06 × combo); the colour warms toward your ink as the combo builds; hits ≥60 damage get fat ticks and a snap ring.
- Kill: fat ticks, a 60px ring, and a splat above.

**Ink tank** (canvas, 18 × 76px, 50px right of the crosshair)
- Glass capsule with a three-shade liquid whose surface sloshes with camera turn and strafe.
- Bubbles while refilling; a sub-cost line (red when you can't afford a bomb); a rim that flashes red when low.
- Hides after 1.4s full; LOW INK pill.
- Bomb-aim chip: fill bar and "70%".

**Damage feedback**
- Direction arcs: 18u ring segments with a pointer, glowing in the attacker's ink; up to 6, 1.6s each.
- Low-HP vignette: opacity (.42 − hp)/.32, pulsing under 20%.
- Ink smears on screen (canvas fallback; ScreenFX takes over in the shipping build).

**Map**
- Minimap:
  - frame bg #22314a with white/ink ring
  - dots: circles for allies, diamonds for enemies
  - you: an arrow with a halo
  - a "[TAB] MAP" chip
- Big map = the **diorama**. `main.js:1120` always passes `expanded:false`, so the 2D expanded map with beacons and legend (`hud.js:1093-1280`) is dormant.
- Holding TAB swoops the real camera to an overhead view. Overlay elements:
  - tilt-shift blur bands (top 28%, bottom 22%)
  - "STAGE MAP / name / DAY" header
  - pins: ground dot, stem, badge; allies [1]–[3] with weapon icon and respawn count, base [4], and you as an arrow
  - a snapping cursor and a dashed jump arc
  - click, A or 1–4 to super jump

**Other HUD elements**
- Ally tags:
  - team pill with name and weapon
  - fades and shrinks with distance (14–34 m)
  - off-screen: an edge circle with an arrow
  - an ally-down ping marks where an ally was splatted
- Feed (right): max 5 items, 4.2s each. Your own kills appear as kill cards instead (bottom centre, max 2, 2.2s).
- Callouts: FIRST / DOUBLE / TRIPLE / QUAD SPLAT!, WIPEOUT!, REVENGE!, SHUTDOWN!, STREAK ×N, on a ribbon; 2.4s.
- Intro line-up: team cards slide in beside a VS splat; about 2.9s.
- Banners: READY? (per-letter), GO! on a splat, "1 minute left!" (slides across), TIME'S UP!, SPECIAL!; then the 10…1 countdown.
- Splatted card: killer-ink splat, "SPLATTED BY", name, respawn ring, super-jump hint.
- Judge (`hud.js:399-482`):
  1. 0.8s: drumroll starts; bars race to 43%.
  2. 2.3s: numbers show "??.?%" and shake.
  3. 3.45s: bars spring (easeOutBack 2.2) to the true share; clash splat.
  4. 3.75s: "X WINS!" appears.
  5. 5.1s: resolves.
- Prompts: bottom pill with keycaps.

## 6. Boss HUD (`hud-boss.js`)
- **Boss bar** (top 6.7u, 52u wide):
  - emblem on a spinning splat; cracked in phase 3; stars while OPEN
  - plate with name, ENRAGED tag, and three phase ◆ pips
  - HP track: stripes; a white chip trail that holds .6s then drains; weak-point flash with a gold rim; notches at 66% and 33% that burst when passed
  - lock shield while invulnerable; gold stun meter; % disc (gold at ≤20%); gold "OPEN!" sticker
- **Move callouts:** SLAM!, INCOMING!, SWEEP!, CHARGE!, BROOD!, FRENZY!, OPEN!
  - They follow the boss on screen, are kept out of a 15 × 10.5u ellipse around the crosshair, and pin to the screen edge with an arrow when the boss is off-screen.
  - CHARGE! shows the charge direction.
- **Damage numbers:** your hits are summed over .45s, scaled by log(damage), gold for weak points; CRIT! and IMMUNE pops.
- **Title card** (~2.75s), then phase banners (PHASE 2!, SHELL CRACKED!), then an ending: SUNK! (the boss rolls over and sinks) or TIME'S UP! (it scuttles away).

## 7. Responsive and mobile
- One scale unit, text floors, vw clamps, and `env(safe-area-inset-*)` added to edge offsets (`ui.css:1168`).
- The only breakpoint is What's New at ≤ 5:4; there are reduced-motion variants.
- **There is no touch or mobile handling at all:** no touch events, no on-screen controls, and hover drives the tilts. The viewport meta disables zoom.

## 8. Roblox port notes

**Structure**
- Use separate ScreenGuis: HUD (DisplayOrder 10), Menus (20), HudOver (30), Wipe/News (60). Set `IgnoreGuiInset`, `ResetOnSpawn=false`, `ZIndexBehavior.Sibling`, and `ScreenInsets.DeviceSafeInsets` for anything anchored to screen edges.
- Scaling: give each ScreenGui a root Frame sized to Viewport/s, with a `UIScale` of s = u/16, where u = min(W/100, H·1.7778/100).
  - Author everything in 1600×900 reference px and anchor to edges with `AnchorPoint` plus scale positions, exactly like the CSS offsets.
  - Recompute on `ViewportSize` changes.
  - Text floor: TextSize = max(floor/s, value).

**Primitive mapping**
- Rounded rect: `UICorner`. Asymmetric organic radii → use one averaged radius, or 9-slice images.
- One ring: `UIStroke`. The white + ink double ring needs two nested Frames, each with a stroke. The hard offset shadow is a duplicate Frame behind; soft shadows become a blurred 9-slice image or are dropped.
- Text:
  - `UIStroke` (Contextual, Round joins, thickness ≈ .085 × TextSize, colour #15121c), plus a duplicate label offset .085em down for the hard shadow.
  - Inline keycaps: a `UIListLayout` row of TextLabels and keycap Frames.
  - Letter-spacing: I don't believe Roblox has a tracking property; fake it with U+200A spaces or drop it.
- Gradients: `UIGradient` for linear fills, bars and glare (animate `Offset`). Radial glows and conic rings need images. Circular progress (respawn ring, charger ring, pause clock) → two half-ring images with a `UIGradient` transparency, or a sprite sheet.
- Clipping and masks:
  - `ClipsDescendants` is rectangular and, as far as I know, ignored on rotated objects. Use a `CanvasGroup` (clips to `UICorner`, rotates, has `GroupTransparency`) for tilted cards with art, the orb or tank liquid, and the minimap.
  - Clip-path shapes (tape, ribbons, tickets, notches) become images or 9-slices.
  - Splat reveals: scale a splat image over the old art instead of clipping.
- Blur: UI can't blur what's behind it. Enable `Lighting.BlurEffect` while pause, modals or news are open (it blurs the 3D, as the CSS did), and pre-blur the stage-art backgrounds offline.
- Canvas pieces:
  - Wipe: layered images (wavy edge with drips in a and b, dot overlay, splat and droplet sprites) tweened on the 380 / 500 / 1000 ms timeline.
  - Tank: CanvasGroup capsule plus a tiled wave ImageLabel.
  - Minimap: `EditableImage` or a top-down render.
- Tilt vs entrance: put entrance offset and UIScale on a wrapper, and `Rotation` on the inner element (AnchorPoint .5,.5). Replace perspective tilts with ±2° rotation plus parallax offset.
- World anchoring (tags, nameplates, callouts, damage numbers, diorama pins): use `Camera:WorldToViewportPoint`. `BillboardGui` only suits the simple ally tags.

**Motion mapping**

| CSS | TweenService |
|---|---|
| `--spring` | Back Out |
| `--out` | Quint Out |
| `--in` | Quart In |
| `--spring2` | no built-in (Back's overshoot is fixed): use a custom spring or two chained tweens |

- There are about 150 `@keyframes`. Build one keyframe runner ({t, props, easing} lists on Heartbeat) rather than hand-chaining tweens.
- Springs: port `Spring` from `ui-util.js:66` (semi-implicit Euler, 1/120 s substeps), or use Fusion Springs:

  | Spring | ω (rad/s) | ζ |
  |---|---|---|
  | Focus cursor | 23.7 | .72 |
  | Menu default | 16.1 | .62 |
  | Map morph | 13.8 | .76 |

**UI library**
- Fusion 0.3 is worth it for the 14 state-heavy menu screens: its Spring and Tween state objects match the CSS feel. React-lua plus a motion library is fine if the team prefers React.
- Keep the HUD imperative (RenderStepped with dirty-checked writes), exactly as `hud.js` does.

**Focus and gamepad**
- Port the custom focus manager: spring ring, spatial scoring, per-screen graphs, left/right adjust.
- Turn off Roblox's own selection (`Selectable=false`, `AutoSelectGuiEnabled` off) and bind inputs through `ContextActionService`.

**Image assets to export** (white on transparent, tinted with `ImageColor3`; split into base + ink-mask layers where part of the art takes team ink)
1. About 10 seeded splats (plus outlined versions), 3 organic blobs, drips and drip strips, the ink-band edge, wipe edges with tongues, droplets.
2. Squid glyph (with eye layer), squidlet, roster badge (outline / fill / gloss), death icon, splat icon.
3. Seven weapon icons, the bomb, and the slam and storm specials.
4. About 45 `GLYPHS` (`ui-icons.js:162-215`) plus the spawn and facing-arrow icons.
5. Twelve award icons with their "cut" layer, medal ribbon, rank shield; boss emblem (normal and cracked, with boss-ink and weak-glow layers), boss side silhouette, 7 move icons, boss glyph.
6. Keycap 9-slice, mouse L/R/M, View/Start/D-pad icons.
7. Logo splat (a and b) and drips.
8. Crosshair parts (dashed rings, brackets, arch, notches, segment ring, lock diamond), the damage arc, the shield ring, half-rings.
9. Tiles and 9-slices: dot, stripe, squid school, grain, torn tape, notched ticket, ribbon, boss band, sparkle star, cloud.
10. Orb blob with a tileable wave; tank capsule.
11. Stage renders (4 stages × day/dusk × hero/small; reshoot them in Roblox), layout thumbnails, 7 splashtag patterns (3 tint layers each), news heroes.
12. Sounds: render the WebAudio sounds offline to .ogg (e.g. with `OfflineAudioContext`) and upload them.

**Fonts**
- **Rubik:** available as a Roblox cloud font. A community list gives it as `rbxassetid://12187365977` ([gist](https://gist.github.com/cxmeel/38f6d9ba5dc5fd048489a37853bcaa87)).
- **Titan One:** I couldn't confirm it. It isn't in that list, and although Roblox has been adding Google Fonts to the [Creator Store](https://create.roblox.com/store/fonts) ([announcement](https://devforum.roblox.com/t/fonts-in-creator-marketplace-81-new-fonts/2164977)), someone should check Toolbox › Fonts.
  - Closest built-in substitute: Fredoka One (`rbxasset://fonts/families/FredokaOne.json`) with a UIStroke.
  - Luckiest Guy gives a comic, all-caps alternative.
  - Builder Sans Extra Bold or Gotham Black work as body fallbacks.
  - As far as I know, you can't upload your own font files.

**Mobile touch layout** (proposal; nothing exists today)
- The Roblox default thumbstick sits bottom-left, which clashes with the minimap. Move the minimap to top-left below the top bar (inset about 58px), at about 11u. Tapping it opens the diorama; tap a pin to super jump.
- Bottom-right thumb zone (about 35% × 45% of the screen):
  - FIRE: large, in the corner
  - SQUID (hold): left of FIRE
  - JUMP: above FIRE
  - BOMB (hold, drag to aim): above-left
- SPECIAL: make the top-right orb tappable when it shows READY, and mirror it near FIRE.
- Look: drag on the right half of the screen.
- Raise the kill cards and prompt to about 8u so thumbs don't cover them.
- Keep hit targets at least 64px. The code entry needs a real TextBox so the OS keyboard appears.

**3D behind the menus**
- Use the real Camera (Scriptable) on a client-side showcase set: pedestal kid, 8-kid lobby line-up, results podium, attract/stage fly-over. Keep the left scrim so the right half stays clear, exactly like the original.
- Use `ViewportFrame` plus `WorldModel` for small portraits (profile, chips, locker tiles). Budget them: the locker can show 40+ tiles, so render them in sequence and cache.
- The diorama map is a camera tween to the overhead shot, with pins placed via `WorldToViewportPoint`.
