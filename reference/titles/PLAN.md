# INKWAVE titles: plan (2026-10-12)

> **LIVE in WIP (2026-10-12).** Every recommendation (D1–D11) was used. Build records are in `build/`:
> - `CONTRACT.md` (who owns what);
> - `A/` (data, TitleService, the admin `title` command);
> - `B1/` (render core + LOOK_GUIDE);
> - `B2/` (overhead, TAB rows, lobby);
> - `C1`–`C3/` (the 21 other looks);
> - `art/` (26 uploaded textures);
> - `coordinator/CHANGES.md` (fixes + the live check).
>
> Live check: titles above bots in a match, every TAB row, and the Developer title over the lobby walker.
> Full suite: 4826 passed, 1 failed (the pre-existing TestingMap check), 92 skipped.
>
> How it differs from the plan:
> - Everything is UI with normal blending (no additive glow); Shadow Aura beams and Inferno embers are 3-D Rigs.
> - Billboards are pixel-sized for both size classes.

Renamed from "name tags" to **Titles** on 2026-10-12 at the user's request (files moved from `reference/nametags` to `reference/titles`). The existing admin `nametags` tool, which shows plain names overhead, is a different feature and keeps its name.

Cosmetic titles: a styled player name with its own VFX and animation, shown **above the player's head in a
match** and **in the server list** (the TAB leaderboard). There are **23 titles to sell later, in two sets, plus 1 developer title**:
- **Set 1** (01–10): standard titles from the first brief and its two reference videos.
- **Set 2** (11–23): bigger "showcase" titles from the 12:05–12:06 reference videos, added 2026-10-12 (§3b).

The shop comes later. For now an admin gives a title (to themself or others) with a new admin command, `title`.

Nothing in the game has changed yet. Roblox Studio wasn't connected while this was written, so the code facts below
come from the newest local mirror, `reference/quest_toast_live/code/mirror` (2026-10-11). Re-check the line numbers
against the live place before building.

**Videos** (in `media/`, 1920x1080, 30 fps). Each title video shows:
- the title above a teammate's head in a match, first at real size, then a camera push-in close-up;
- the same player's row in the TAB server list;
- the VFX / motion / row notes.

| Video | What |
|---|---|
| `titles_overview.mp4` | Set 1 (10 titles + Developer) animating side by side |
| `titles_overview2.mp4` | Set 2 (13 titles) animating side by side |
| `titles_serverlist.mp4` / `titles_serverlist2.mp4` | the full TAB board with Set 1 / Set 2 titles on every row |
| `title_<Id>.mp4` ×24 | one per title (ids in §3 and §3b) |

Render with `tools/render_all.sh <scene…>` (one worker) or `tools/render_worker.sh <1-3> <scene…>` (three in parallel).

The preview is a deterministic canvas renderer (`preview/src`, built by `preview/build.py`, recorded by
`tools/render_all.sh`). It uses the real Roblox fonts from Studio's `content/fonts`, and **only effects Roblox UI
can do**:
- uniform scale, rotation, position, transparency;
- UIGradient colour / offset / rotation;
- UIStroke, and stacked stroke copies for glow;
- ImageLabels, rotated thin Frames, per-letter TextLabels, clipped copies;
- 3-D ParticleEmitters.

There is no non-uniform text stretch and no image fill inside text, because Roblox can't do either.

---

## 1. What the reference videos show

Copies are in `refs/` (the Desktop originals can vanish). Frames and contact sheets are there too.

| Ref | Look | Became |
|---|---|---|
| `ref_a_1043.mov` (0.35 s) + `ref_a_full_1043-28.mov` (11 s, same style) | Bold sans "Liam". Vertical gradient: saturated cyan on top, white at the bottom. Soft cyan bloom. White 4-point twinkles, 1-3 alive, each about 0.5-0.8 s, on and around the letters. The text itself doesn't move. | **03 Frost Glint** |
| `ref_b_1044.mov` (6.9 s) + `ref_b_full_1044-08.mov` (8 s) | Gold gradient: bright yellow on top, cream at the bottom. Dark under-shadow. Yellow lightning arcs: 2-3 alive, jagged, redrawn every few frames, reaching about one name-width past the name (mostly above and to the sides). Square pixel glints pop and fade. | **07 Gold Volt** |

| `ref_c_1205-06.mov` (7.5 s) | Four titles in a row: a blue nebula cloud with white 5-point stars; red smoke with flying playing cards; a serif fire name with gold swirl ribbons and a firework burst; a gold streak band with scrolling gold bars. | **11 Nebula Drift, 12 High Roller, 13 Royal Fireworks, 14 Gold Rush** |
| `ref_d_1205-53.mov` (7 s) | A purple crest behind the name: a one-eyed fanged face, flaming bat wings fading to orange tips, purple fire on top, embers. | **15 Fang Crest** |
| `ref_e_1206-27.mov` (14 s, three pages) | A red moon in dark haze; an eclipse disc with corona and a long lens flare; green flames; a purple void with crystal shards; lime goo splatter with holes; green mist with bubbles; a cyan energy vortex; a purple flame band with orbiting dots and aura beams down the body. | **16–23** (Blood Moon, Eclipse, Hexfire, Void Shards, Acid Splat, Swamp Gas, Storm Vortex, Shadow Aura) |

In refs A and B the title sits just above the head, and the name is about 1.3x the head's width at that distance. In refs C-E the effects are as big as the name or bigger (a "showcase" size).

Refs C-E show a third-party VFX pack (its name is written on every title). Set 2 redraws those styles as **our own art with our own names**. Don't import the pack's textures or models unless they were bought with a licence that covers this game. See the IP review: VFX textures were re-uploaded without permission once before.

## 2. Where titles show (today's game)

- **Above heads (match only).**
  - Nothing names players overhead today. Humanoid name displays are off (AvatarService.TemplateBuilder 181-184, AvatarKid 163-164).
  - The only overhead names are the admin `nametags` toggle (`AdminController.NameTags`: Lift 0.9 studs, 240x56 px, Builder Sans).
  - Health bars (`MatchHud.Screens.EnemyBars`) sit at **Lift 0.55** on the puppet's `HeadTop` / `SquidTop` attachment, AlwaysOnTop with a line-of-sight ray, MaxDistance 150.
- **Server list = the TAB leaderboard.**
  - Code: `MatchHud.Screens.LeaderboardScreen`. Template: `StarterGui.UI.LeaderboardQuestsScreen`.
  - Each row is `Row.Bar` (849x50, **ClipsDescendants**) holding `Player` (230x40 px, FredokaOne, TextScaled), `Score`, `Kills`, `Deaths`, `Assists`.
  - Bots are listed. The local row gets a highlight ring (lines 475-483).
  - Roblox's own PlayerList is disabled (`InputController` 357-360).
- **Lobby.**
  - Players have no character there (`RotationService.holdInLobby`, `CharacterAutoLoads = false`).
  - The lobby has no player list either. Only `LobbyController.GiftPicker` lists players.
  - `LobbyController.LobbyView` shows **your own** display puppet on a pedestal.

So the plan covers:
1. overhead titles in matches;
2. the TAB rows;
3. as a proposal (D2): your own title over your lobby pedestal puppet, plus a small lobby server list.

## 3. The titles

Sizes are "title px" at the overhead TextSize of **32 px** (1080p). Everything scales with TextSize, so the server
list rows use the same numbers.

| # | Id | Title | Rarity | Font (Roblox built-in) | Look | VFX | Equip / idle motion | Video |
|---|---|---|---|---|---|---|---|---|
| 01 | `FreshInk` | Fresh Ink | Common | FredokaOne | White name, outline in your **team ink** | Ink drip forms under a letter every 2.6 s, stretches and falls; 6-drop splash on equip | Stamp 1.45x to 1x (back-out 0.45 s); slow 3 s bob | `title_FreshInk.mp4` |
| 02 | `BubblegumPop` | Bubblegum Pop | Rare | FredokaOne | Pink to lilac, white outline, pink glow | Bubbles rise from behind the letters and pop with a ring; 8-bubble burst on equip | Elastic inflate (0.7 s); letters hop in a wave every 3 s | `…_BubblegumPop.mp4` |
| 03 | `FrostGlint` | Frost Glint | Rare | Montserrat Bold | Cyan to white, cyan bloom (**ref 1**) | 4-point twinkles (1-3 alive), falling frost dust | Frost-in (0.86x to 1x + white sweep); shine band every 4.5 s | `…_FrostGlint.mp4` |
| 04 | `TidalWave` | Tidal Wave | Epic | FredokaOne | Scrolling water gradient, navy outline | Foam spray flicks off the wave crest; foam line under the name | Letters roll in like a wave; travelling sine wave + tilt | `…_TidalWave.mp4` |
| 05 | `ToxicOoze` | Toxic Ooze | Epic | Luckiest Guy (caps only) | Acid lime to green, toxic glow pulse | 3 goo drips on the lobby's 3.9 s Ooze cycle (drop a blob, snap back); bubbles pop on top | Letters plop down one by one; slow wobble | `…_ToxicOoze.mp4` |
| 06 | `Inferno` | Inferno | Epic | Bangers (caps only) | Flickering fire gradient | Flame licks along the top (flipbook); rising embers (3-D emitter) | Ignites left to right (white flash per letter); uneven breathing | `…_Inferno.mp4` |
| 07 | `GoldVolt` | Gold Volt | Legendary | Montserrat Bold | Gold to cream, dark under-shadow (**ref 2**) | Lightning arcs (2-3 alive, re-jittered 20x/s), pixel glints, flash on big strikes | A bolt strikes the name (flash, 1.25x pop); micro-jolts | `…_GoldVolt.mp4` |
| 08 | `Glitch` | Glitch | Legendary | Builder Mono Bold | White core, cyan / magenta split | Slice tears, digital blocks, scanlines, a letter that flickers to a wrong glyph | Types in behind a block cursor, then a glitch burst | `…_Glitch.mp4` |
| 09 | `HoloFoil` | Holo Foil | Legendary | Builder Sans ExtraBold | Pastel iridescent foil that **shifts as the camera turns** | Prism diamond glints, light motes, rainbow sheen | Foil reveal (0.5x to 1x with a twist); sheen every 3.5 s | `…_HoloFoil.mp4` |
| 10 | `CosmicOrbit` | Cosmic Orbit | Mythic* | Builder Extended Bold | White to violet, spinning pink / cyan outline | 3 stars orbit the name with comet trails (behind and in front), nebula, twinkles | Warps in (star streak, shockwave ring, pop); glow pulse | `…_CosmicOrbit.mp4` |
| DEV | `Developer` | Developer | Dev only | Builder Sans ExtraBold + Builder Mono | `</> DEV` badge + white name; the outline cycles through every team ink | Ink splats burst behind letters and fling drops; badge shine | Badge slams in; letters pop out of an ink splat | `…_Developer.mp4` |

\* Mythic isn't a tier in the game yet (weapon-ideas plan D5). If it's not wanted, Cosmic Orbit becomes Legendary.
Prices in the videos are placeholders for the future shop (D6).

### 3.1 Per-title build spec (the VFX and the tweens)

"Copy" means an extra TextLabel with the same text stacked under or over the main label (the codebase already
does this for `UiFx.Shine` and the shadow cells). Glow is 1-2 copies with a thick, mostly transparent UIStroke.

**01 Fresh Ink (Common)**
- Style:
  - FredokaOne, white fill.
  - UIStroke 3.2 px in the wearer's team ink, read from the combatant's `PaintOwnerId` through `InkColors`, so it changes with the palette.
  - Shadow copy: dark, 0.45 opacity, +2.6 px down.
- VFX, drip:
  - Every 2.6 s (±25 %), on a random letter without a descender.
  - Form 0.35 s: the bulb grows 0 to 2.7 px radius, back-out.
  - Stretch 0.5 s: the stem grows to 13 px, in-out sine.
  - Release 0.45 s: the stem retracts while the drop falls 35 px (quad-in) and fades.
  - Built from 2 ImageLabels (drip, drop) in team ink.
  - Equip splash: 6 drops fly out radially over 0.5 s.
- Motion:
  - Equip: scale 1.45 to 1 (back-out 2.4, 0.45 s), fade in 0.1 s.
  - Idle: bob ±1.1 px on a 3 s sine.
- Row: same outline, one drip every 4 s.

**02 Bubblegum Pop (Rare)**
- Style:
  - FredokaOne.
  - Fill: vertical `#FFA6EA` to `#FF5FC8` (0.5) to `#B07BFF`.
  - White 2.7 px outline, 2 pink glow copies, plum shadow.
- VFX, bubbles:
  - One every 0.42 s, each living 2 s.
  - Rise 48 px (ease-out) with a ±2.6 px wobble. Radius 1.9-4.2 px.
  - 35 % draw in front of the text, the rest behind.
  - Pop: a ring grows to 2.1x in 0.16 s.
  - Pool of 6 ImageLabels.
  - Equip: 8 bubbles burst out and pop.
- Motion:
  - Equip: elastic inflate 0 to 1 (0.7 s).
  - Idle: every 3 s each letter hops 5.8 px and scales 1.1x (0.32 s each, stagger 0.06 s). This needs per-letter labels.
- Row: 2 bubbles and the hop.

**03 Frost Glint (Rare, reference 1)**
- Style:
  - Montserrat Bold.
  - Fill: vertical `#00B8FF` to `#1FCBFF` (0.4) to `#A8EEFF` (0.66) to `#FFFFFF`.
  - 1 px `#0A4A78` outline, 2 cyan glow copies.
- VFX:
  - Twinkles (star4 ImageLabels):
    - one every 0.42 s (±80 %), each living 0.75 s;
    - scale 0 to 1 over the first third (back-out), then 1 to 0 (quad-in);
    - spin 1.2 rad/s, radius 5-10.5 px;
    - pool of 4, so 1-3 are alive at once, as in the reference.
  - Frost dust: soft dots falling 45 px over 2.6 s.
  - Equip: 5 twinkles, staggered 0.08 s.
- Motion:
  - Equip: scale 0.86 to 1 (out-cubic 0.45 s), fade 0.3 s, white sweep 0.7 s.
  - Idle: a shine copy with a 20° band (width 0.16) crosses every 4.5 s (0.7 s, in-out sine).
- Row: 1 twinkle about every 0.9 s, plus the shine.

**04 Tidal Wave (Epic)**
- Style:
  - FredokaOne.
  - Fill: horizontal, periodic `#0A3FD6 · #1AA6F0 · #9AF7FF · #1AA6F0 · #0A3FD6`. It scrolls one period every 2.4 s: animate `UIGradient.Offset` and wrap it.
  - Navy outline 2.9 px.
- VFX:
  - Spray: 2 drops every 0.12 s from the letter at the wave crest. Ballistic: vx ±35 px/s, vy −70 to −115 px/s, gravity 224 px/s². Each lives 0.65 s.
  - Foam line: a scrolling foam-strip ImageLabel 20 px under the name.
  - Equip: a 10-drop splash.
- Motion:
  - Equip: letters rise 29 px, back-out, stagger 0.05 s.
  - Idle: per letter, dy = −4.5 px · sin(2πt/1.5 − 0.6·i) and tilt ±0.09 rad.
  - Each letter's gradient Offset is set from its x, so the water stays continuous across the letters.
- Row: half the amplitude, no spray.

**05 Toxic Ooze (Epic)**
- Style:
  - Luckiest Guy.
  - Fill: vertical `#EFFF5A` to `#82F21E` (0.45) to `#25A82C`.
  - Outline 3.2 px `#0A3A10`.
  - Green glow copies pulsing (sine, 3.2 rad/s).
- VFX:
  - 3 drips, staggered 1.3 s, each on a 3.9 s cycle:
    - rest 0.8 s at 5 px;
    - ooze down to 14 px over 1.2 s;
    - hang 0.6 s with a jiggle;
    - pinch off a blob (falls 51 px in 0.8 s);
    - snap back to 0.7x (back-out 0.4 s);
    - recover over 0.9 s.
  - This cycle matches the lobby's `DripStyle "Ooze"` (`DripMath.oozeStretch`), so reuse that curve.
  - Toxic bubbles pop on top, one every 0.55 s.
- Motion:
  - Equip: letters drop from −35 px (quad-in 0.35 s, stagger 0.06 s). They land with a spring scale kick of +18 % (2.6 Hz, damping 6).
  - Idle: the whole title wobbles ±1.7° on a 2.4 s cycle.
- Row: 1 short drip and the glow pulse.

**06 Inferno (Epic)**
- Style:
  - Bangers, tracking 1 px.
  - Fill: vertical `#FFF4A8` to `#FFC22A` (0.3) to `#FF6A1A` (0.62) to `#D0161C`.
  - Offset flickers ±0.08 (two sines, 11 and 17.3 rad/s).
  - Outline 2.9 px `#3A0505`, flickering orange glow.
- VFX:
  - Flames: 5 flame-flipbook ImageLabels behind the top edge, 24-35 px tall, each flickering at its own rate.
  - Embers: a **3-D ParticleEmitter** on HeadTop (Rate 10, Lifetime 1.3, Speed 1.5-2.5 studs/s up, SpreadAngle 25, Size 0.08 to 0, colour `#FFE27A` to `#FF3A12`, LightEmission 1, Drag 1). The engine draws it, so it is cheap.
- Motion:
  - Equip: each letter ignites 0.06 s after the one before it. It goes from charcoal to a white flash to the fire gradient and scales 1.25 to 1 over 0.18 s. Its flame grows in 0.3 s.
  - Idle: scale breathes 1 ± 0.02 (two sines, 5.1 and 8.7 rad/s).
- Row: 2 flames and 3 embers, drawn in 2-D.

**07 Gold Volt (Legendary, reference 2)**
- Style:
  - Montserrat Bold.
  - Fill: vertical `#FFF07A` to `#FFD92E` (0.35) to `#FFE56B` (0.72) to `#FFF6C8`.
  - No outline. Shadow `#2A1A00` at 0.75, +2.6 px down. Gold glow copies.
- VFX:
  - Bolts:
    - a new one every 0.16 s (±90 %), each living 0.22 s;
    - three kinds: an arc over the top (45 %), a side whip out past the name (30 %), and one across the letters (25 %);
    - the polyline is re-jittered every 0.045 s;
    - layers: glow 8 px at 0.14, mid 3 px at 0.45, core 1.3 px at 0.95. 60 % get a branch.
  - Bolts in Roblox:
    - 8 segments per bolt;
    - each segment is a thin rotated Frame (the core) plus a stretched soft-line ImageLabel (the glow);
    - a pool of about 48.
  - Pixel glints: one every 0.24 s, each living 0.5 s. Squares of 3-9 px (a Frame plus a soft glow) hold for 60 % of their life, then fade.
  - Flash: on 35 % of strikes the shine copy goes to 0.5 for 0.06 s, with a ±1 px jolt.
- Motion:
  - Equip: a bolt draws down from 4 name-heights above (0.2 s).
  - Then the white flash fades from 1 to 0 over 0.35 s, the name scales 1.25 to 1 (back-out), and 6 pixels burst out.
- Row: arcs every 0.5 s at half reach, pixels every 0.6 s.

**08 Glitch (Legendary)**
- Style:
  - Builder Mono Bold, tracking 1.3 px.
  - White fill, 1.6 px dark outline.
  - Cyan `#00E6FF` and magenta `#FF2BD6` copies at ±1.1 px.
- VFX:
  - Bursts: every 1.9 s (±50 %), each lasting 0.3 s.
    - The RGB split jumps to ±2.6-5.8 px.
    - 5 horizontal bands shift ±14 px, re-randomised every 0.05 s. Each band is a ClipsDescendants Frame holding a copy of the name.
    - Up to 7 digital blocks (Frames) flash around the name.
  - Scanlines: a scanline-strip ImageLabel at 13 % scrolls down.
  - Pixel dust: small squares rise.
  - Letter flicker: every 0.9 s a random letter shows `#$%&@!?01<>/` for 0.07 s.
- Motion:
  - Equip: types in one letter every 0.045 s behind a blinking cyan block cursor, then a burst.
- Row: tears every 3 s at ±6 px.

**09 Holo Foil (Legendary)**
- Style:
  - Builder Sans ExtraBold.
  - Fill: rotation 30°, periodic pastel `#FF9AE8 · #B9A8FF · #7CE8FF · #8DFFC8 · #FFF3A0 · #FF9AE8`.
  - **Offset = 0.6 × the viewer's camera yaw relative to the wearer + 0.05·t**, so the foil shifts as you move around the player, like a holo card.
  - White-to-lavender outline 2.2 px, shifting the opposite way.
- VFX:
  - Prism diamond glints: one every 0.38 s, each living 0.6 s, 4.5-8 px, random pastel hue.
  - Light motes rise 42 px over 2.2 s.
  - Rainbow sheen: a 30° band every 3.5 s, lasting 0.8 s.
- Motion:
  - Equip: scale 0.5 to 1 (back-out) and rotation −17° to 0 over 0.55 s, plus a white sweep.
- Row: the offset drifts with time; 1 glint every 1.1 s.

**10 Cosmic Orbit (Mythic)**
- Style:
  - Builder Extended Bold.
  - Fill: vertical `#FFFFFF` to `#E0CEFF` (0.45) to `#8A6BFF`.
  - Outline 2.4 px with gradient `#FF4FD8 · #4FD8FF · #FF4FD8`. Its UIGradient Rotation spins 60°/s.
  - Purple glow pulsing every 2.5 s.
- VFX:
  - 3 orbiters (a white star, a pink one, a cyan one):
    - ellipse rx = name/2 + 18 px, ry = 13 px, tilt −7°, 1.5 rad/s (one lap every 4.2 s);
    - on the far half they draw behind the text (ZIndex swap) at 62 % size and 55 % alpha;
    - each has 7 trail ghosts.
  - Nebula: two soft blobs (purple, teal) breathe behind the name.
  - Twinkles: one every 0.28 s.
- Motion:
  - Equip: a star streaks in from the left (0.25 s), a shockwave ring expands (0.6 s), the name pops 0 to 1 (back-out 2.2, 0.45 s), and the orbiters fade in.
- Row: 1 orbiter on a flat ellipse, plus the spinning outline.

**DEV Developer (developers only)**
- Badge:
  - A dark pill, 72x30 px.
  - 2.2 px outline whose gradient cycles through the inks.
  - `</>` in Builder Mono, in the current ink; `DEV` in Builder Sans ExtraBold, white.
  - Shine sweep every 3 s.
- Name:
  - Builder Sans ExtraBold, white to `#E4E8FF`.
  - 3.2 px outline that cycles through the 8 free-for-all inks (tangerine, cobalt, mint, bubblegum, lemon, grape, aqua, magenta), 1.6 s per colour, smoothstep.
- VFX: ink splat ImageLabels pop behind a random letter every 1.7 s (0.18 s pop, fade over the last 30 %). Each flings 3 drops.
- Motion:
  - Equip: the badge slams in from −70 px at −20° (back-out 0.35 s), a big splat lands behind the name, and the letters pop in (stagger 0.03 s).
- Row: badge and cycling outline, one splat every 3.2 s.

### 3.2 Textures to make (transparent PNGs, through the existing localhost upload pipeline)

| Texture | Used by |
|---|---|
| star4 (4-point twinkle) | Frost Glint, Cosmic Orbit |
| soft dot (radial) | glows, motes, embers (row), nebula |
| drop | Fresh Ink, Tidal Wave, Toxic Ooze, Developer |
| drip (stem + bulb) | Fresh Ink, Toxic Ooze |
| bubble | Bubblegum Pop, Toxic Ooze |
| ring | Bubblegum Pop, Cosmic Orbit |
| flame flipbook (4x4) | Inferno |
| diamond | Holo Foil |
| splat x3 | Developer. Reuse the game's ink splat art where it exists. |
| soft line (bolt glow) | Gold Volt |
| scanline strip | Glitch |
| foam strip | Tidal Wave |

The game already has droplet, splat and shine art (`droplet.png`, splats, `UiFx.Shine`). Check those first.
VFX textures must be uploaded under the group, as `shot-vfx` learned.

## 3b. Set 2: showcase titles (from the 12:05–12:06 videos)

Numbering continues from Set 1; the developer title is labelled DEV.

| # | Id | Title | Rarity | Font | Look | VFX | Equip / idle | Video |
|---|---|---|---|---|---|---|---|---|
| 11 | `NebulaDrift` | Nebula Drift | Epic | Montserrat Black | Icy blue name | Blue nebula cloud (additive puffs), white 5-point stars, star dust | Cloud blooms open, name rises in; slow cloud spin | `title_NebulaDrift.mp4` |
| 12 | `HighRoller` | High Roller | Legendary | Oswald Bold | Orange-red name, yellow outline | Red casino smoke; playing cards fly out, spin and flip; sparks | Deck bursts open (12 cards), name slams; "jackpot" pulse every 2.2 s | `…_HighRoller.mp4` |
| 13 | `RoyalFireworks` | Royal Fireworks | Epic | Merriweather (outline-bolded) | Serif fire-gradient name | Gold calligraphy ribbons, fireworks every 1.3 s, ember glow, falling sparks | Ribbons draw in; a glint rides each ribbon | `…_RoyalFireworks.mp4` |
| 14 | `GoldRush` | Gold Rush | Legendary | Titillium Web Bold | Gold bevelled name | Molten gold band with streaking gold bars, sparks off the ends | Band wipes open; shine every 2.6 s | `…_GoldRush.mp4` |
| 15 | `FangCrest` | Fang Crest | Mythic | Denk One | Pink name in a crest's jaws | One-eyed purple crest, flaming bat wings (orange tips), fangs above / below, purple fire, embers | Wings unfold, fangs bite, eye opens; flap, flicker, blink every 4 s | `…_FangCrest.mp4` |
| 16 | `BloodMoon` | Blood Moon | Legendary | Grenze Gotisch Bold | Gothic blood-red name | Cratered red moon (surface turns), dark haze, red embers | Moon rises; glow pulse every 3 s | `…_BloodMoon.mp4` |
| 17 | `Eclipse` | Eclipse | Mythic | Arimo Bold | Fire-gradient name, black outline | Black sun with corona and turning rays, long lens flare, diamond-ring sparkle | Disc slides across the sun, flare flash; rays turn, flare breathes | `…_Eclipse.mp4` |
| 18 | `Hexfire` | Hexfire | Epic | Permanent Marker | Hand-drawn lime name | Green witch-fire at the ends and on top, orbiting wisps, green embers | Green ring flash, flames grow; flames lick | `…_Hexfire.mp4` |
| 19 | `VoidShards` | Void Shards | Legendary | Zekton (outline-bolded) | Glowing violet name | Black void with purple rim, crystal shards on tilted orbits | Shards implode into orbit; orbit + spin | `…_VoidShards.mp4` |
| 20 | `AcidSplat` | Acid Splat | Rare | FredokaOne | Lime name | Acid goo splatter with burned holes, drips, new splats plop in | Big splat slams in with spray; wobble + drips | `…_AcidSplat.mp4` |
| 21 | `SwampGas` | Swamp Gas | Rare | Builder Sans Bold | Lime name | Rolling green mist, bubbles that pop, buzzing specks | Mist seeps up from below; mist rolls | `…_SwampGas.mp4` |
| 22 | `StormVortex` | Storm Vortex | Legendary | Roboto Bold | Ice-cyan name | Cyan energy arcs on tilted orbits over a dark core, crackles | Vortex spins up, name pops; constant spin | `…_StormVortex.mp4` |
| 23 | `ShadowAura` | Shadow Aura | Mythic | Builder Sans ExtraBold | Lilac name | Purple-black flame band, ring of 12 orbs, aura beams down the body | Band ignites, orbs spiral in, beams fade down; orbit + shimmer | `…_ShadowAura.mp4` |

Every font is a Roblox built-in. Merriweather and Zekton only ship one weight, so they're made bold with a UIStroke in the fill gradient plus a dark outline copy.

### 3b.1 Per-title build spec

Sizes at TextSize 32. "3-D" means a ParticleEmitter or Beam on the head rig (§3b.2); everything else is BillboardGui UI.

**11 Nebula Drift (Epic).**
- Name: Montserrat Black. Fill `#F4FBFF` to `#A8D6FF` (0.45) to `#5B9DFF`. Stroke 1.6 px `#0B2A66`, blue glow copy.
- Cloud (3-D, Center): smoke-puff flipbook.
  - Colors `#1F5FE0` / `#3C8CFF` / `#0E2F8A`, LightEmission 1.
  - Rate 6, Lifetime 2.5 s, RotSpeed ±15°/s, Size 1.8 to 2.6 studs, Transparency 0.5 to 1.
- Stars: 5-point ImageLabels, one every 0.22 s. Each lives 0.9 s, is 4-8.5 px, scales in with back-out, then scales out.
- Star dust: one dot every 0.07 s.
- Equip: `:Emit(10)` with a 0.7 s size bloom. The name rises 10 px and fades in over 0.5 s.

**12 High Roller (Legendary).**
- Name: Oswald Bold at 1.06x. Fill `#FFE680` to `#FF9A1A` (0.4) to `#E8261A`. Stroke 2 px `#FFE38A`, dark red glow copy.
- Smoke (3-D): `#C0120A` / `#FF2A12`, LightEmission 1.
- Cards (card ImageLabels, front and back art):
  - one every 0.2 s from the name's ends;
  - each arcs outward (gravity 45 px/s²) and spins ±2.5 rad/s;
  - flip: `Size.X` × cos(3-8 rad/s · age);
  - each lives 1.5 s; 25 % pass in front of the name.
- Equip: 12 cards fan out over 1 s, and the name slams in from 1.5x to 1 (back-out 2).
- Idle: a jackpot pulse every 2.2 s (spring scale +7 %, 3 Hz).

**13 Royal Fireworks (Epic).**
- Name: Merriweather, fill `#FFE08A` to `#FF8A1A` (0.45) to `#C8160C`. Bolded by a 1.1 px stroke in the fill gradient plus a 3.8 px dark outline copy.
- Ribbons:
  - 2 tapered gold ribbons: sprites, or Beams with a ribbon texture across 4 attachments.
  - They're revealed by a UIGradient Transparency wipe over 0.7 s.
  - A glint rides each ribbon every 2.9 s.
- Fireworks: a 16-spoke burst flipbook every 1.3 s, alternating sides, 0.9 s each.
- Ember smoke behind the name (3-D, additive), and falling gold sparks.

**14 Gold Rush (Legendary).**
- Band: a gold glow ImageLabel, W + 2.6 × text size wide, with a horizontal transparency gradient. It opens with `Size.X` 0 to 1 (out-cubic 0.4 s).
- Streaks: 16 thin Frames inside the band (ClipsDescendants), 10-50 px long, scrolling left at 45-135 px/s, 30 % of them white.
- Sparks fly off both ends of the band.
- Name: Titillium Web Bold, fill `#FFF7C8` to `#FFD23A` (0.4) to `#F0A21A` (0.75) to `#C27410`. Stroke 1.9 px `#4A2A00`, shine every 2.6 s.
- It fits the 50 px TAB row as-is, so it's the best Set 2 row title.

**15 Fang Crest (Mythic).**
- Art: one sprite sheet with separate pieces, so they can move: 2 wings, the face, the eye, the upper and lower fang rows, and a purple flame flipbook.
- Wings: unfold from −63° to 0 (back-out 1.4, 0.6 s), then flap ±3.4° (3 rad/s).
- Fangs: bite in from ±16 px (back-out 2, 0.25-0.55 s).
- Eye: opens at 0.6 s, then blinks every 4 s (0.15 s).
- Name: Denk One, fill `#FF9AD0` to `#E0287A`, stroke 1.9 px `#2A0420`, purple glow.
- Embers: 3-D, orange, LightEmission 1.
- Row: fangs and glow only.

**16 Blood Moon (Legendary).**
- Moon: a sphere ImageLabel with baked red shading, plus a crater layer turning at 0.08 rad/s inside a circular mask (UICorner 1), plus a red rim.
- Glow pulses every 3 s.
- Haze: dark smoke puffs as UI with normal blending (dark smoke can't be additive).
- Name: Grenze Gotisch Bold at 1.1x, fill `#FF6A5A` to `#A00C0C`, stroke 2.2 px `#0D0000`, black glow copy.
- Equip: the moon rises 38 px (out-cubic 0.8 s).

**17 Eclipse (Mythic).**
- Corona: a radial glow plus a rotating ray ImageLabel (18 rays, 0.15 rad/s, ray length flickers).
- Disc: a black ImageLabel with a thin gold rim.
- Flare: a horizontal streak about 3x the name's width, breathing on a 2.9 s sine.
- Name: Arimo Bold, fill `#FFD04A` to `#FF6A1A` (0.5) to `#D0161C`, stroke 2.9 px black.
- Equip: the disc slides in from the right (in-out cubic 0.5 s), then the flare flashes and the name fades in.
- Idle: a diamond-ring star every 3 s.

**18 Hexfire (Epic).**
- Flames: the Inferno flame flipbook tinted green with ImageColor3, 6 instances at the ends and over the top.
- Wisps: 3 orbiting dot trails (or 3-D Trails on spinning attachments). Green embers.
- Name: Permanent Marker, fill `#EAFF7A` to `#7CF21E` (0.5) to `#18B02A`, stroke 2.2 px `#062A05`.
- Equip: a green ring flash (0.5 s) while the flames grow (0.4 s).

**19 Void Shards (Legendary).**
- Void: dark smoke puffs (normal blending) plus purple rim puffs (3-D, additive).
- Shards: 9 crystal ImageLabels on tilted elliptical orbits at 0.4-0.9 rad/s, spinning, with a ZIndex swap so they pass behind and in front of the name.
- Equip: the shards implode from 4x radius in 0.7 s.
- Name: Zekton at 1.12x, bolded by a 1.3 px stroke in the fill gradient plus a 3.8 px dark outline copy. Fill `#F7E2FF` to `#B56BFF`.

**20 Acid Splat (Rare).**
- Goo: 5 splat ImageLabels (art with burned holes). They slam in (0 to 1.15 to 1) and wobble ±5 %.
- A new splat plops in every 2.2 s and fades.
- Drips: 3 on a 2.4 s cycle, `#7AD81A`. Equip throws a 10-drop spray.
- Name: FredokaOne, fill `#F6FF9A` to `#A6EC2A`, stroke 2.9 px `#1F3A05`.

**21 Swamp Gas (Rare).**
- Mist (3-D): `#2A8A1A` / `#4AC82A` / `#6AE04A`, LightEmission 1. It rises from below and rolls as the attachment sways ±8 px.
- Bubbles: one every 0.35 s; each rises 38 px and pops.
- 5 dark specks buzz around.
- Name: Builder Sans Bold at 1.04x, fill `#EEFF9A` to `#6AD81A`, stroke 1.9 px `#0E2A06`.

**22 Storm Vortex (Legendary).**
- Arcs: 5 cyan energy arcs, built as 3-D Beams (or Trails) on attachments spinning around the head. LightEmission 1, width tapering to 0.
- Spin ramps up from 0 over 0.8 s.
- Dark core of smoke puffs.
- Crackle: the Gold Volt bolt module in cyan, about every 0.7 s.
- Name: Roboto Bold, fill `#F0FFFF` to `#5FE6FF`, stroke 1.6 px `#002A33`.

**23 Shadow Aura (Mythic).**
- Band: dark smoke puffs plus 9 purple flame flipbooks (3-D, additive).
- Orbs: 12 on an ellipse at 0.9 rad/s, with a ZIndex swap. They spiral in from 3x radius.
- Aura: 3 Beams from the head rig to the feet (Width0 0.5, Width1 1.2 studs, purple, LightEmission 1, scrolling texture). They fade in 0.6 s after equip.
- Name: Builder Sans ExtraBold, fill `#F6D6FF` to `#B04BFF`, stroke 1.9 px `#1A0030`.

### 3b.2 What Set 2 changes in the build

- **Glow layers are 3-D.** Roblox UI has no additive blending, so a bright cloud built from ImageLabels looks flat.
  - The glowing clouds, mist, rim light, vortex arcs, embers and aura beams go on a small **head rig**: a Model with attachments Center, Left, Right and Spin.
  - The rig is welded to the puppet's HeadTop (SquidTop in squid form). It carries ParticleEmitters and Beams with LightEmission.
  - The name, cards, crest, moon, shards and goo stay BillboardGui UI.
- **Showcase billboard sized in studs.**
  - Set 1 titles use an offset-sized billboard (constant pixels).
  - A Set 2 title mixes in 3-D effects, which shrink with distance, so its billboard uses a studs-based Size (scale plus a small pixel minimum). The name and the effects then stay in proportion.
  - FX room: about 6 × 2.6 studs.
- **LOD.**
  - Full detail runs on the nearest **3** showcase titles; the rest drop to the name plus a static glow.
  - Rigs are pooled. Emitters get `Enabled = false` at Lite and are destroyed on despawn.
- **Rows.** Every Set 2 title has a row version that fits the clipped 50 px TAB row: a shrunk cloud or glow, 1-3 particles, no wings, moon only behind the first letters. Gold Rush and Eclipse read best; the server-list video shows all 13.
- **Hidden rules** are the same as Set 1: walls, splatted players, enemies swimming in ink, and your own title. The aura beams follow the body, so they must hide with the puppet (FirstPersonHidden, squid form).

### 3b.3 New art for Set 2 (original, made for this game)

| Art | Used by |
|---|---|
| smoke-puff flipbook x4 variants (white, tinted by Color) | Nebula Drift, High Roller, Royal Fireworks, Blood Moon, Eclipse, Void Shards, Swamp Gas, Storm Vortex, Shadow Aura |
| 5-point star | Nebula Drift |
| playing card front (diamond, heart) + back | High Roller |
| tapered ribbon + firework burst flipbook | Royal Fireworks |
| gold band glow + streak bar | Gold Rush |
| crest pieces (2 wings, face, eye, 2 fang rows) + purple flame flipbook | Fang Crest, Shadow Aura |
| moon sphere + crater layer | Blood Moon |
| corona rays + black disc + flare streak | Eclipse |
| crystal shard | Void Shards |
| goo splats x3 with holes + drip | Acid Splat |
| energy arc Beam texture | Storm Vortex |
| aura Beam texture | Shadow Aura |

The flame flipbook (Inferno) is reused, tinted green (Hexfire) and purple (Fang Crest, Shadow Aura).

## 4. How it's built in Roblox

### 4.1 Data

- **`ReplicatedStorage.Shared.Config.TitleConfig`** (new, pure data, deep-frozen). One entry per title:
  - Id, DisplayName, Rarity, SortOrder;
  - FontFace;
  - Fill (ColorSequence, Rotation, Periodic + ScrollPeriod);
  - Stroke (thickness, colour or ColorSequence, TeamInk flag), Glow stack, Shadow;
  - `Motion = { Equip = preset, Idle = preset, params }`;
  - `Fx = { { Kind = "Twinkle", ... }, ... }`;
  - `Row = { Fx overrides }`;
  - `DevOnly`.

  The numbers in §3.1 go in here.
- **Catalog**: each title is an `ItemCatalog` cosmetic with `Slot = "Title"` (`cosmetic(id, "Title", ...)`).
  - Ownership uses the existing **`OwnedCosmetics`**: no new storage, and `InventoryService:GrantItem` already writes cosmetics (Inventory 522-528).
  - **Gotcha:** `Ownership.isAutoUnlocked` grants any cosmetic with `Price <= 0` at its UnlockLevel (Ownership 61-63). Titles need `isAutoUnlocked` to return false for `Slot == "Title"`. Otherwise every player gets them all for free, the Developer title included.
  - The live shop lists only `ShopKeys()` (arsenal ids), so titles stay out of it until the shop work.
- **Equipped title**: a new profile field `EquippedTitle` (string, `""` = none).
  - This is **schema v7**. It touches Migrations v6 to v7 (add `""`), ProfileSchema (`KNOWN_FIELDS` / `new` / `reconcile` / `validate` / `toView`), Types.Player, a `ProfileV7` fixture, and specs.
  - Reconcile drops an equipped title the profile doesn't own (and Developer for non-developers).
  - D4 offers a session-only test instead, with no schema change.
- **Replication**: the server writes the equipped id to the combatant record attribute **`TitleId`**.
  - Add `Keys.CombatantAttributes.TitleId`. `CharacterService.CombatantStore` writes it with the other record fields (144-162) and on equip.
  - It also writes a Player attribute `TitleId`, for the lobby, where there's no record.
  - The HUD Store picks it up once it's added to `Store.apply` and `ROSTER_FIELDS` (Store 137-146), so the board rebuilds when someone changes titles. No new remote.
- **Developers**: a server-only list `DevTitles.Users` (ServerScriptService), defaulting to the two admin UserIds (2353469988, 68666864).
  - On profile load, a developer with no title equipped gets `Developer` (D5).
  - The `Developer` id is refused for anyone else, by reconcile, by the admin command and later by the shop.

### 4.2 Client

New `StarterPlayerScripts.Client.Controllers.TitleController` with:
- `TitleStyle`: builds a title from config for a Surface, `"Overhead"`, `"Row"` or `"Preview"` (the future shop card).
  - The label is a single TextLabel, or per-letter TextLabels when the motion needs letters.
  - Styling: UIGradient, UIStroke (+UIGradient), glow and shadow copies, a shine copy, and an `Fx` Frame layer.
- `TitleMotion`: equip and idle curves (outBack, elastic, spring kick, sines).
  - Reuse InkSplat / DripMath curves where they match. Ooze = `DripMath.oozeStretch`.
- `TitleFx/<Kind>`: one module per effect.
  - Kinds: Drip, Bubbles, Twinkle, FrostDust, Spray, FoamLine, Ooze, Flames, Embers3D, Bolts, Pixels, GlitchSlices, Scanlines, Prism, Motes, Orbit, Nebula, Splats, BadgeShine.
  - API: `new(layer, params, seed)`, `Step(t, dt, lod)`, `Destroy()`.
  - Fixed-size pools, no Instance churn per particle, no TweenService per particle.
- **`OverheadTitles`**: pooled BillboardGuis, like `AdminController.NameTags`.
  - Adornee: `HeadTop`, or `SquidTop` in squid form, through `CharacterVisualController:GetAttachment` (1649-1655).
  - `StudsOffsetWorldSpace` (0, 1.05, 0) with `SizeOffset` (0, 0.5), so the name's baseline clears the 0.55 health bar.
  - Size 320x120 px (offset, so the size on screen stays constant). The FX layer gets headroom above the name.
  - `AlwaysOnTop = false`, so walls hide titles. `MaxDistance` 120.
- **Visibility** (D3):
  - Players with a title show it. Players without one show nothing, as today.
  - Your own title never shows overhead.
  - Splatted players, and enemies hidden swimming in ink, show nothing (EnemyBars' rule: `CharacterState.GetInfo(state).Submerged`).
  - The admin `nametags` modes keep working: Admin mode stays a plain through-walls name label, and Everyone mode shows the player's title when they have one.
- **Leaderboard rows** (`LeaderboardScreen`):
  - Decorate once in `_entry` (404-416).
  - Restyle in `_rebuild` right after the highlight code (after 483), keyed by `row.Id`.
    - Hide `Bar.Player.Text` / `Shadow` and put a Row-surface title in the Player cell.
    - Force TextColor3 white under a gradient, because a UIGradient multiplies with it.
  - The FX layer sits under `Bar`. Bar clips, so particles stay inside the row.
  - Animate only from `Step(shown)`. Never write Transparency on template parts, because UiScreens' fade records and restores those.
  - The local highlight ring stays.
- **Lobby** (if D2 = yes):
  - The Overhead surface goes on `LobbyView`'s pedestal puppet (your own title; you can see it here).
  - Optional: a small "In this server" list (top-right, toggled with Tab in the lobby), with Row-surface titles.

### 4.3 Performance budget (LOD)

| LOD | When | What runs |
|---|---|---|
| Full | the nearest **6** on-screen titles within 60 studs | style + motion + all FX (and the 3-D embers) |
| Lite | other on-screen titles within 120 studs | style + idle motion, no FX |
| Off | off-screen, beyond MaxDistance, or hidden by the rules | BillboardGui disabled |

- One RenderStepped step drives every title, with 2-D FX updated at ≤ 30 Hz.
- FX drop to Lite on Graphics Quality ≤ 3 (D8).
- Rows animate only while the board is open, with at most 2 particles per row.
- Worst case at Full: about 6 titles × 60 GuiObjects. Gold Volt and Glitch are the heaviest.
- Profile a 10v10 bot round with every title (`TestingMap`, `MinTeamSize`) before shipping.

## 5. Admin test: `title` (step 4 of the request)

One ModuleScript, `AdminService.Commands.title` (see `reference/admin_panel/HOW_TO_ADD_A_COMMAND.md`). The panel
picks it up with no client code.

```lua
return {
	Name = "title",
	Aliases = { "givetitle" },
	Group = "Data",
	Description = "Give and equip a title (none = take it off)",
	Order = 435,
	Args = {
		{ Name = "title", Type = "Choice", Options = { Choices = { --[[TitleConfig ids]] "none" } } },
		{ Name = "players", Type = "Players", Optional = true, Default = "me", Options = { Bots = true } },
	},
	Guards = { Guards.MaxTargets(1, 50) },
	Run = function(ctx, title, targets) ... end,
}
```

- **Players**:
  1. Grant the cosmetic if it's missing: `InventoryService:GrantItem(player, id, "admin:<caller>")`.
  2. Set the profile's `EquippedTitle` with `DataService:Update` (then `RequestSave`).
  3. Update the record and Player `TitleId`. Everyone sees it at once.
  - `none` takes the title off and keeps ownership.
  - The result says "(Studio profile store)" in Studio, like `give`.
- **Bots** (testing only): set only the bot record's `TitleId` for this round, so an admin can see every title overhead in a solo Studio playtest.
- **Guard**: `Developer` only for `DevTitles.Users`. Anyone else gets "The Developer title is for developers only".
- **Specs**: `Admin/Title.spec`:
  - grant + equip; already owned; `none`;
  - the developer guard; bots are record-only;
  - Studio store note; catalog entry; RemoteFuzz unaffected (it goes through the existing DebugCommand).
- **Test recipe**:
  - Studio → `\` → `title FrostGlint`: your TAB row shows it.
  - `title GoldVolt <bot>` (repeat for other bots), then Deploy into the bot round: the bots wear the titles overhead.
  - Two-player Studio test (Clients and Servers): each player sees the other's title.

## 6. Build order

| Milestone | Work | Checks |
|---|---|---|
| M0 | Answer D1-D11 | |
| M1 Data | TitleConfig, catalog cosmetics + the auto-unlock exclusion, schema v7 (`EquippedTitle`), `Keys` TitleId, CombatantStore write, DevTitles, Store fields | Data/Migrations v6→v7 goldens, ProfileSchema, ItemCatalog, Keys/Contracts counts |
| M2 Renderer core | TitleStyle, TitleMotion, Fx framework, then the two reference titles (Frost Glint, Gold Volt) and Fresh Ink | Titles/Style, Fx pool caps, Destroy cleanup, Edit-mode preview capture vs these videos |
| M3 Overhead | OverheadTitles + visibility + LOD | Titles/Overhead spec (self hidden, splatted, swimming enemy, walls, LOD caps) |
| M4 Server list | LeaderboardScreen hooks | Hud/Leaderboard additions (row styled, white TextColor, overlay under Bar, animates only while shown) |
| M5 The other 8 Set 1 titles | one Fx module each, parallel helpers | per-Fx specs + previews |
| M5b Set 2 | head rig + studs-sized showcase billboard, the new art (§3b.3), then the 13 titles | showcase LOD cap, rig cleanup on despawn / squid form, previews vs these videos |
| M6 Admin | `title` command | Admin/Title.spec, Admin/Catalog |
| M7 Lobby (D2) | pedestal title (+ server list) | Lobby specs, playtest |
| M8 Perf + playtest | 10v10 profile, 2-player test, compare live captures with these videos | full suite, playtest notes in CHANGES.md |

M5 suits the parallel-agents workflow: one helper per Fx module, each with its own spec and preview, with no
shared files except TitleConfig rows.

## 7. Decisions

| # | Question | Recommendation |
|---|---|---|
| D1 | Keep these 10 designs and names, or swap some? | Keep. 03 and 07 match your references. |
| D2 | Lobby: show your own title over your pedestal puppet? Add a small lobby server list? | Yes to the pedestal title. The list is optional (the lobby has no player list today). |
| D3 | Overhead: only players who equip a title, or a plain name for everyone else too? | Only tagged players. Titles stay special and the match view stays clean. |
| D4 | Does the admin grant persist (OwnedCosmetics + new `EquippedTitle` field, schema v7) or last only for the session? | Persist. The shop needs the same data, and the test then matches reality. |
| D5 | Developer title: the default for developers (they can switch), or always forced? Who counts as a developer? | Default, switchable. The same two UserIds as AdminConfig, in their own list. |
| D6 | Rarity tiers (Mythic is new) and prices | Common 500 / Rare 1,500-2,000 / Epic 4,000-5,000 coins; Legendary 10k coins or Robux; Mythic Robux. Set when the shop is built. |
| D7 | Command name `title` (the existing `nametags` tool, which shows plain names overhead, keeps its name) | `title` + alias `givetitle` |
| D8 | A "reduce effects" setting? | Not now. Follow Graphics Quality automatically. |
| D9 | Do bots wear random titles in bot rounds? | No. Only the admin test sets them, for one round. |
| D10 | Two sizes of title: standard (Set 1) and showcase (Set 2)? | Yes. Showcase titles use the studs-sized billboard, the head rig and a lower Full-LOD cap (§3b.2). |
| D11 | Ship all 23, or a first wave? | A first wave of about 8: the three reference titles (Frost Glint, Gold Volt, Fang Crest) plus a spread of rarities. Spread the four green titles (Toxic Ooze, Hexfire, Acid Splat, Swamp Gas) across later waves. |

## 8. Names

All title names are original. None uses the series' own terms; see the IP review. "Fresh" and "ink" are ordinary
words.
