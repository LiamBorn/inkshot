# Top 3 show — plan (2026-10-21)

The last part of the match end, today's **top-5 line-up** (Top5PlayersScreen, T 14.1 → 20.35 s), is replaced by the Figma
frame **Top3** (Splatoon UI › InkShot, group `1217:883`). The top 3 players drop onto a **random announce spot of the
current map**, play their rank celebrations, and three orange goo plates show **place + name**, **this match's
splatters**, **lifetime splatters** and **the gun they used, in its rarity colour**. The MVP shot and the team bars that
play before it stay as they are.

**Decided 2026-10-21 (user): "Go with the recommended suggestions" — every ★ pick, D1–D23, is chosen (§12).**

**Status: BUILT + LIVE in WIP (2026-10-21)** after "Studio is open, build this entire plan": five parallel sessions
(import, screen, stage, server, spots) under `build/CONTRACT.md`, then the lead's swap and `MatchEndConfig.LineupStyle =
"Top3"`. Record: `build/lead/CHANGES.md` (rollback there). Live round-end playtest PASSED the same evening (3 rotation
round ends on Tidewater; captures in `build/lead/captures/`). Before the build: plan + 7 videos + a mock-up; the code facts in `code_map/MAP.md`
came from saved copies and were re-checked live at B0.

Files: `code_map/MAP.md` (the code map) · `videos/top3_*.mp4` (7 videos) + posters · `preview/` (the three.js mock-up:
`src/top3.js` demos, `src/plates.js` the Figma plates, `src/stage3d.js` Tidewater + puppets + landing ink, `src/poses.js`
the clips) · `tools/record.mjs` (port 9941) + `tools/render_videos.sh` · `figma/` (exports) · `video_ref/` (your recording,
copied) · `frames/` (its contact sheets).

---

## §1 What you asked → where it is

| # | Your ask | Plan |
|---|---|---|
| 1 | Animations, tweens and effects for the entire frame | §4 F1–F13 (plates, droplets, place words, count-ups, idle, exit) + §3 the timeline |
| 2 | Animations for the top 3 players | §5 A1–A8 (Super Jump drop-in, rank celebrations, the hold) + camera C1–C4 |
| 3 | The weapon's rarity colour where it says "Using" | §6 R1–R5 (ItemRarity's tiers and colours; skins use the skin's tier) |
| 4 | Include the total splatters | §7 (this match's splats from the Showcase, counted up) |
| 5 | "Total Lifetime Splatters" for the top 3 | §8 (the profile's lifetime splats, a new Showcase field, counted up with +N) |
| 6 | A random place on the map for the announcement, per map | §9 M1–M8 (spots in each map, server random, Tidewater's 9 spots, fallback) |
| — | "Replace the current one with this one" | §3 + §11: only part 3 (the line-up) is replaced; the MVP shot, the bars and the wipes stay |

**Your earlier picks this plan keeps** (memory check, per the owner-picks rule):
- the splat wipe between the parts (10-09), the MVP shot with its push-in, the bars with the "??" suspense;
- LOBBY as the only skip button and the gamepad default (match_end D7), the XP / coins strip as the match-end reward
  readout (match_end D3), both at today's place and time;
- the ink look's ¼-speed InkSplat motion (TimeScale 4) for presence motion;
- **no drips** on this goo plate: it is the same Figma Group 516 plate you had the drips removed from on 10-21 (the coin
  line); it keeps its droplets flicking out, no dripping anywhere;
- the Epic / Legendary shimmer every 3 s and "skin name first" (the WeaponSlots cards' picks, 10-19);
- Reduce Motion stays ignored game-wide.

**Reversals, stated** (each behind a switch, see §12):
- **2nd right, 3rd left** as the Figma frame draws them. This reverses your 10-09 pick D10 (2nd stands left, 3rd right)
  (`Top3.SecondSide = "Right"`; "Left" brings back the old sides).
- Today's rank-1 Victory loop becomes **Cheer, then Victory** (the loop is kept as the hold after the cheer).
- Today's top-5 parts that the frame doesn't draw go away: 4th / 5th, the award titles, the score cards, the YOU tag.

**What your reference video shows** (5.2 s, `video_ref/reference.mov`, sheets in `frames/`): a fade to black
(0.4–0.9 s) and back on a street corner of the map; a camera push-in (≈1.0 → 2.0 s); the three placed around the street
(1st centre front, 2nd right, 3rd left on a car roof); a label under each (place + name on a brush stroke, "N Tags",
"N Lifetime" for the 1st only, `using "<weapon>"` with the weapon name in a rarity red); the 1st drops in from above
(1.3–1.6 s); all three keep emoting; then "CASE DROP" cards drop in at the top (3.0 s, 5.0 s).
Taken from it: the drop-in (as INKWAVE's Super Jump), the push-in, labels that ride with the players, the rarity-coloured
weapon name, the lifetime number (for all three, as you asked). Not taken: the fade to black (the splat wipe stays), the
brush stroke (your Figma plates replace it), the case drops (not asked; no match-end crates exist today, §12 D22).

---

## §2 The Figma frame (Top3, `1217:883`)

- A 1920 × 1080 GROUP at (2296, 7033) on the InkShot page: `Background` (the baseplate picture, a stand-in for the 3D
  world, not imported), `Version` (Fredoka Bold 20, black at 38 %, centred at y 1016), and three place groups of 375 × 208.
- **Positions** (frame px, group top-left): **1st (790, 791)** centre and lowest; **2nd (1277, 669)** right; **3rd
  (303, 669)** left. The 1st is lower because it stands closer to the camera.
- **Each group:**
  - the plate `Group 516`, 375 × 100: Droplets 1–5, Outline, Body, Bar, Waves (Shade, Light), Bar Line, Gloss. It is
    the FinalGameplayHUD coin line's goo plate, stretched ×1.06 wide and ×1.12 tall;
  - the title row on the bar: the place word (Fredoka Bold 30) + the name (Fredoka Bold 25, white), 10 px apart,
    centred near x 170 of the group;
  - three lines at +96 / +137 / +178 (41 px apart), Fredoka Bold 25, centred on the plate outline's centre (x 183.6):
    `137 Splatters` (white), `36,203 Lifetime` (gold #FFE100 → #EDA600), `Using ` (white) + `“InkBlaster”`
    (#FFFFFF → #999999, which is the Common look);
  - every text: 0.54 px letter spacing, a 2 px outside outline #0A0A12, a hard shadow 1.5 px down at 90 %.
- **Place words** (top → bottom gradients): 1st gold #FFE100 → #EDA600, 2nd silver #FFFFFF → #7C7C7C, 3rd bronze
  #FFCF55 → #7B5301.
- **Layer names to fix on import:** the left group is named "2nd Place" but reads "3rd"; every title group is named
  "1st Place"; every text is "Reason". The build names them First / Second / Third.
- **Fonts:** the frame's Fredoka Bold becomes FredokaOne in Roblox. FredokaOne runs about 7 % wider at one size
  ("137 Splatters" measured 164 px at 25 px against the frame's 151 px), so sizes × 0.93 keep the drawn footprint
  (the mock-up does this; checked against the frame, `shots/figma_compare.jpg`).
- **Art:** the plate's layers exported as SVG (`figma/dl/g516_*.svg`). Roblox gets one plate picture (no droplets) plus
  five droplet pictures, uploaded once and shared by the three plates.

---

## §3 Where it plays: the timeline

Today (code_map A2): wipe 1 covers 0 → 1.25 · MVP from 1.40 · wipe 2 at 6.20 · bars from 7.60 (drumroll 8.40, hit
≈ 11.05) · **wipe 3 at 12.70 → line-up revealed at 14.10** · cards pop 14.70 → 15.10 · LOBBY + XP strip at 15.30 · the
vote takes over at **20.35** (lobby servers). On match servers there is no vote: RETURNING TO LOBBY covers at **18.75**.

The Top 3 takes the same slot (the part keeps its 7.65 s; `MATCH_END_SHOW` stays 20.35, so no Results or vote length
changes). Part time **l = T − 14.10**:

| T (s) | l (s) | Beat |
|---|---|---|
| 12.70 → 13.95 | — | wipe 3 covers (as today). Under it: the 3 puppets are built, the spot from the Showcase is resolved |
| 14.10 | 0 | reveal on the spot; camera at its start pose (14 studs back, 5 up, −12° round, FOV 56) |
| 14.10 → 15.70 | 0 → 1.6 | **C1** push-in to the end pose (FOV 50), ease in-out |
| 14.15 / 14.70 | 0.05 / 0.60 | **3rd**: landing marker / lands → plate 3 at 0.65 |
| 14.85 / 15.40 | 0.75 / 1.30 | **2nd**: marker / lands → plate 2 at 1.35 |
| 15.30 | 1.20 | **LOBBY + XP strip** (ButtonsAt 1.2, unchanged), XpTick, LEVEL UP! |
| 15.55 / 16.10 | 1.45 / 2.00 | **1st**: marker / lands (bigger splash, a camera kick) → plate 1 at 2.05 |
| 16.10 → 17.50 | 2.0 → 3.4 | the 1st's lines count up; its "Using" stamps in at 2.9 |
| 15.10 → 19.1 | 1.0 → 5.0 | celebrations: 3rd Wave from 1.0, 2nd twirl from 1.7, 1st Cheer from 2.4 → Victory |
| 17.7 → 20.10 | 3.6 → 6.0 | the hold: plates breathe and glint, the camera drifts, the players breathe in their pose |
| 18.75 | 4.65 | match servers: RETURNING TO LOBBY covers (unchanged) — everything has landed and read by then |
| 20.10 | 6.0 | **F11** the plates dry away |
| 20.35 | 6.25 | the vote takes over (lobby servers), `show:Leave()` (unchanged) |

- Skipped parts close up as today: no MVP → the bars start at 0; FFA / Gun Game (no two teams) → MVP then Top 3.
- **Sounds** (D20 ★ reuse): the Victory / Defeat / Draw jingle at the reveal (unchanged); a landing sound per player (the
  Super Jump landing's, else today's `LineupPop`); `LineupPop` per plate (3rd, 2nd, 1st, 1st last as today's "best
  last"); XpTick / LevelUp unchanged.

---

## §4 The frame's motion (ask 1)

Plate time **p** = seconds since that plate's reveal (its player's landing + 0.05 s). Curves are the game's InkSplat ones
(`Client.UI.InkSplat`, ported 1:1 in the mock-up's `kit.js`).

| Id | What | Timing / curve |
|---|---|---|
| F1 | The goo plate splats on | InkSplat **Splat** at the ink look's ¼ speed (TimeScale 4): 0.2× → 1.12× at p 0.36 → 1× at 0.92, a 24° turn settling to 0, alpha in 0.16 s |
| F2 | Its five droplets fly out | from under the plate's centre to where the frame draws them, p 0.08 → 0.42 (out-cubic), scale 0.3 → 1.25 → 1. **No drips** |
| F3 | The place word stamps in, then a metal shine | **Stamp** (1.6× → 0.96 → 1) at TimeScale 2 from p 0.16; a white band sweeps across the gold / silver / bronze word, p 0.62 → 1.12 |
| F4 | The name slides in | from −22 px with a fade, p 0.26 → 0.56; place word + name shrink together to fit the bar (≤ 300 px). **Changed 2026-10-21 (user, after the live playtest: "fix the name overlap"):** it now slides in from the RIGHT (+22 px) and never comes closer than the 10 px gap to the place word; from the left it passed under the word for the first ~70 ms |
| F5 | "N Splatters" drops in and counts | drops from −12 px (back-out) at p 0.44; counts 0 → N over 0.85 s; a 1.12× punch when done |
| F6 | "N Lifetime" drops in and counts | at p 0.58; counts (lifetime − this match) → lifetime over 0.9 s from 0.7; a gold **+N** floats up 24 px and fades (p 0.72 → 1.72); a 1.1× punch at 1.62 |
| F7 | "Using" drops in, the gun stamps in its tier colour | line at p 0.72; the name stamps (Stamp, TimeScale 2) at 0.84; tier effects R2–R4 from 1.05 |
| F8 | The 1st's gold glow | a soft radial glow behind the 1st plate from p 1.2, 55 % ± 25 % at 0.38 Hz (switch `Top3.FirstGlow`) |
| F9 | Idle jelly breathing | from p 1.2: squash ±1.1 % at 0.8 /s, each plate out of phase; droplets bob ±1.2 px |
| F10 | Gloss glint | a soft white band across the plate (masked to its silhouette) every 4 s, 0.9 s per pass — UiFx.Shine with a white silhouette mask (the 10-06 lesson: coloured art needs one) |
| F11 | Out | InkSplat **dry** (1 → 0.85 + fade, 0.35 s) at l 6.0, just before the vote cut |
| F12 | Order | 3rd → 2nd → 1st, 0.7 s apart, each plate 0.05 s after its player lands |
| F13 | Version line | static, as drawn (D17) |

- Low quality (`SavedQualityLevel ≤ 3`, today's `LowQuality` flag): F8 and the sparkles off; F9 / F10 stay (cheap).
- The plates are a ScreenGui that **follows the players** (M6): at the end pose on a 16:9 screen they sit exactly where
  the frame draws them; during the push-in and the drift they ride along, as the labels do in your video.

---

## §5 The players (ask 2)

The three are **display puppets**, as today (`CVC:CreateDisplayPuppet`): each player's own R15 avatar, their Showcase
gun and skin, their team ink backpack, no outline. Live characters stay hidden (`SetLiveHidden(true)`, as today). All
poses are procedural (KidPoser / PuppetAnimator): **no animations to upload**. KidPoser already has Victory, Defeat and
the six emotes (Wave 2.4 s, Cheer 2.2, Dance 4.8, Point 1.8, Laugh 2.6, Salute 2.2), plus actions like Inspect.

| Id | What | How |
|---|---|---|
| A1 | Landing marker | the Super Jump ink-column marker (teleport VFX, ShotVfx) on the stand point, 0.55 s before the landing |
| A2 | The drop-in | the puppet falls 34 studs in 0.42 s (accelerating) in the air pose (`SetState KidAir`) with a short ink streak (the Super Jump trail), then the landing splash (ShotVfx) + a splat of their team ink on the floor and a squash |
| A3 | The 1st's landing | the splash × 1.35 and a 0.35 s camera kick (0.35 studs) |
| A4 | 1st: **Cheer, then Victory** | KidPoser Cheer (2.2 s), then today's Victory loop as the hold |
| A5 | 2nd: **a gun twirl** | up, two spins round the grip, onto the shoulder, a nod; then gun-ready. Built on the puppet's existing `PlayAction "Inspect"` / `"Spin"`; if neither reads as a twirl from the show camera, a short Twirl pose is added to KidPoser (procedural, still no upload) |
| A6 | 3rd: **Wave** | the B-wheel Wave (2.4 s): the free hand waves at the camera, the gun stays low; then gun-ready |
| A7 | The hold | today's gun-ready sway (±1.5° at 0.22 Hz) on a different phase per player; each faces the end camera (the side players turn ≈ 24°) |
| A8 | (alt, off) | all three Victory (today's 1st look), or a random emote of the six (D7) |

Camera:
- **C1** push-in from the start pose to the end pose over 1.6 s (ease in-out). Today's line-up pulls back instead (0.6 s).
- **C2** then a slow drift: ±2.2° round the formation at 0.35 rad/s.
- **C3** the 1st's landing kick (A3).
- **C4** no depth of field (as today's line-up), so phones stay fast. The end pose is FOV 50 (today's line-up FOV),
  7.2 studs up, 9° down, 16.9 studs in front of the 1st (today's fallback camera is 16 studs out and 6.5 up).

---

## §6 The rarity colour on "Using" (ask 3)

- **Which weapon:** the Showcase's `WeaponId`, which the server already picks: the gun the player splatted the most
  with this match (guns before the grenade, specials never); no splats → the gun from their loadout at join; a
  grenade-only player gets the Ink Grenade. Its name is `ItemCatalog.Items[id].DisplayName` ("Ink AK", "Ink Sniper", …).
- **Which tier:** `ItemRarity.of(id)` (the HUD's tiers). Today (ItemCatalog RARITY): Common Ink AK, Ink Pistol,
  Ink Grenade · Uncommon Ink Burst Rifle · Rare Ink Shotgun (and Tidal Slam) · Epic Ink Sniper (and Ink Tempest) ·
  Legendary Ink RPG.
- **R1 The look** (D8 ★): the frame's own top-to-bottom gradient, with each tier's light stop on top and its middle stop
  below (ItemRarity's name gradients). The "Using " word stays white, as drawn.

| Tier | Gradient (top → bottom) | Glow (ItemRarity Color) | Effect |
|---|---|---|---|
| Common | #FFFFFF → #999999 (as drawn; ItemRarity 9C9C9C) | — | colour only |
| Uncommon | #70FF91 → #00BC2C | — | colour only |
| Rare | #6EFFF3 → #0095FF | (44, 170, 255) | **R2** one shine as it lands + a soft glow |
| Epic | #FF00EE → #9900FF | (196, 40, 255) | **R3** shine + 5 sparkles + glow, the shimmer again every 3 s |
| Legendary | #FFEA00 → #FF8000 | (255, 176, 0) | **R3** as Epic |

- **R4 Skins** (D9 ★): with a skin, the line reads **"<Skin> <Gun>"** in the **skin's** tier, e.g. `Using “Koi Ink AK”` in
  Legendary gold (the Koi skin is Legendary though the Ink AK is Common); no skin → the gun's name and tier.
- **R5 Mythic:** crates define a 6th tier with no skins yet, and ItemRarity has five. Until ItemRarity gets a Mythic
  entry, a Mythic skin shows as Legendary.

---

## §7 Total splatters (ask 4)

- The number is `ShowcaseEntry.Kills`: this match's splats, the same count the HUD shows. It is already in the payload.
- "N Splatters" as drawn, with thousands separators; **"1 Splatter"** for one (D19).
- It counts up from 0 (F5). The ranking itself is unchanged: score (100·K + 50·A + 300·flags − 25·D), then more kills,
  fewer deaths, more assists, more flags, lower id. Bots are ranked, leavers aren't (today's rules).

---

## §8 Lifetime splatters (ask 5)

- The profile already stores it: `profile.Stats.Kills` (schema v12), all-time splats. **No schema bump.**
- The catch: ProgressionService adds this match's splats at `MatchEnded`, *after* the Showcase is built and sent; at
  most 200 per match; nothing for Custom / Test / no-reward matches; bots have no profile. And only the owner can see
  their profile today.
- **D11 ★ a new Showcase field.** In `MatchMachine._buildShowcase`, each entry gets `Lifetime` = `Stats.Kills` now +
  this match's credited splats (min(Kills, 200), 0 for a no-reward match) and `LifetimeAdd` = those credited splats.
  So the plate shows exactly what the profile will hold a moment later, and counts up from `Lifetime − LifetimeAdd` with
  a "+LifetimeAdd" pop (F6). MatchMachine reads the profile through its MatchEnvironment (it has no DataService today).
  - Alt: mirror `Stats.Kills` into a Player attribute next to `Wins` (DataService already does that for Wins). Useful for
    lobby boards later, but its timing against MatchResults is untested (code_map unverified 8).
- **D12 ★ bots:** no lifetime, so that line folds away and the "Using" line moves up 41 px. Alt: show "—".
- The wording stays as drawn: "N Lifetime" (D18; alt "N Lifetime Splatters", which still fits the plate).
- Late joiners during Results get the snapshot with the field (SendSnapshot), so they see the same numbers.

---

## §9 A random place on every map (ask 6)

**M1 Authoring.** Each map gets a folder `Showcase/Top3` holding one Part per spot: anchored, Transparency 1,
CanCollide / CanQuery / CanTouch off. Its position is **the 1st's feet on the floor** and its front (LookVector) is the
way the three face (toward the camera). Optional attributes: `Weight` (default 1), `Enabled` (default true),
`CameraFov`.
- MatchEndShow already reads optional `map.Showcase.LineupSpot / LineupCamera` markers (no map has any); this extends
  that lookup to a list.
- MapConventions learns the `Showcase` folder: today MapValidator warns about an unknown top-level child, and the
  strict Starter maps must stay at 0 warnings. MatchEndShow's floor and sight rays leave the Showcase folder out.

**M2 The pick (server).** In `_buildShowcase`: list the active map's enabled spots (sorted by name), drop this server's
last pick for that map, take a weighted random one (seeded per match), and send it as `Showcase.Spot` (the spot's name).
Every client resolves the same name, so everyone sees the same place.

**M3 The formation.** One template, solved from the Figma layout (it goes in `MatchEndConfig.Top3.Formation`). The end
camera is 7.2 studs up, 9° down, FOV 50. The stand points are where the rays through the plates' anchor points (each
plate's centre, 40 px below its top) meet a flat floor on a 16:9 screen. In spot space (studs; origin = the 1st's feet,
+X = screen right, +Z = toward the camera):

| | X | Z |
|---|---|---|
| 1st | 0 | 0 |
| 2nd | +10.15 | −6.24 |
| 3rd | −10.00 | −6.24 |
| camera | −0.21 (7.2 up) | +16.88 |
| 2 players (D15) | 1st −3.74, 0 · 2nd +4.55, −6.24 | |
| 1 player | −0.21, 0 | |

Each stand point is then dropped onto the real floor (a ray from 3 up to 6 down, like today's feet snap). Today's
line-up does the same thing in reverse (players placed on the rays through the cards), so that code is reused.

**M4 Validation.** A dev check (`UIController.DevBridge "Top3Spots"` + spec `Tests.MatchEnd.Top3Spots`) runs every spot of
every rotation / queue map and fails on: a stand point with no floor within ±1.5 studs of the spot's height, anything
between the camera and a player's head, the camera inside geometry, or the formation outside MapBounds.

**M5 The fallback** (D14 ★): a map with no valid spot uses today's fallback: rank 1's team spawn pad, facing the map
centre, the camera turned through today's Headings (0, ±20, ±40 … 180°) to the first clear view, with the Top 3
formation.

**M6 The plates follow the players.** Every frame each stand point is projected (WorldToViewportPoint) and its plate is
placed so the projected feet sit 40 px below the plate's top, at the plate's centre, times the UI scale. At the end pose
on 16:9 that is the Figma layout. The plates stay inside the safe area.

**M7 Spots per map** (proposed; Tidewater coordinates are map space, Alpha at −Z, checked in the mock-up's real geometry):

| Map | Spot | 1st's feet (x, y, z) | Faces |
|---|---|---|---|
| TidewaterPlaza | AlphaStage — the Alpha deck, INKWAVE wall behind | (0, 7.75, −133) | +Z |
| | AlphaKraken — in front of the Kraken containers | (−52, 0, −104) | +X |
| | AlphaKiosk — the Tide Snacks kiosk and vending machines | (40, 0, −112) | −X |
| | AlphaPalm — the palm planter, the INKWAVE wall + kiosk sign behind | (22, 0, −50) | yaw −60° |
| | Tower — the centre tower top | (0, 9.75, −9) | −Z |
| | BravoStage, BravoKraken, BravoKiosk, BravoPalm — the mirrored four | (−x, y, −z) | yaw + 180° |
| TestingMap | 3–5 spots placed in Studio at build (no local copy of its geometry) | — | — |
| Starter1v1–4v4 | 1–2 each (the pad deck where the formation fits, the arena middle facing the pad wall), else the fallback | — | — |

**M8 Client-only.** The puppets, the landing ink and the camera are client-only; the real characters are only hidden.
No server teleport, nothing the anti-cheat sees, no new client → server remote.

---

## §10 Edge cases

| Id | Case | What happens |
|---|---|---|
| E1 | 2 players (e.g. a 1v1 duel) | the 2-player layout: 1st left of centre in front, 2nd right of centre behind (D15) — no empty 3rd slot |
| E2 | 1 player | alone in the centre |
| E3 | Nobody ranked (everyone left) | the part is skipped (today's rule for a part without data) |
| E4 | Bots in the top 3 | ranked as today, their bot avatar and name; the Lifetime line folds away (D12) |
| E5 | Long names (20 chars) | the title row shrinks to fit the bar (≤ 300 px); the name is `DisplayName` as today |
| E6 | Ties | unchanged ranking rules (§7) |
| E7 | FFA / Gun Game | no bars part; each puppet lands in its own ink |
| E8 | Match servers | RETURNING TO LOBBY covers at l 4.65: all three have landed by 2.0 and the 1st's plate reads by 3.4; LOBBY there only dismisses the show (unchanged) |
| E9 | Joining during Results | the snapshot carries the Showcase; the part is time-based, so it shows the right moment |
| E10 | Tablet 4:3 / phone 19.5:9 | the same vertical view: on 4:3 the side players move in (still on screen, plates inside); on wide phones more room; plates scale with the screen height through the InkShot screens' Scaler with its phone minimum |
| E11 | Gamepad | LOBBY is selected from l 1.25 (today's rule) |
| E12 | Low quality | no 3D droplets, no shock ring, no camera kick, no sparkles |
| E13 | Lobby (never-deployed) players | unchanged from today (whether they see the show is an open check, code_map unverified 3) |

---

## §11 What goes, what stays (from today's Top5PlayersScreen)

- **Stays:** **LOBBY** (same button, same place, the only skip, the gamepad default) and the **XP / coins strip**
  ("+N XP +N COINS", LEVEL UP!) at the top, both at l 1.2 as today. They move into the new template unchanged.
- **Goes** (as drawn): 4th and 5th, the award titles (Survivor, Mercenary… — only these cards used them), the score
  cards (Score / Kills / Assists / Deaths), the YOU tag and the own-ink name (D16).
- The tester audit's MATCH-17 (players outside the top get no personal result) stays open; it now covers 4th and below.

---

## §12 Decisions — all ★ chosen (user, 2026-10-21)

The user went with every recommendation; the videos show them. The options not chosen stay listed for reference: D4's old
sides (`SecondSide = "Left"`) and today's whole top-5 (`MatchEndConfig.Lineup = "Top5"`) remain one setting away.

| Id | Decision | ★ Chosen | Not chosen |
|---|---|---|---|
| D1 | What the Top 3 replaces | only part 3, the line-up; MVP shot + bars stay | drop the MVP shot too (the 1st is the MVP) |
| D2 | Reveal order | 3rd → 2nd → 1st, 0.7 s apart | all three at once, as in your video |
| D3 | Entrance | a Super Jump drop-in (marker, fall, splash) | already standing when the wipe opens (your video); walking in |
| D4 | Sides | **2nd right, 3rd left, as drawn** — reverses your 10-09 D10 (`SecondSide`) | keep 2nd left, 3rd right |
| D5 | Camera | a 1.6 s push-in, then a slow drift | today's 0.6 s pull-back, then still |
| D6 | Plate placement | the plates follow the players on screen | fixed at the Figma's spots (scale) |
| D7 | Rank clips | Cheer → Victory · gun twirl · Wave | all three Victory; a random emote of the six |
| D8 | Weapon colour look | the frame's top-to-bottom gradient in ItemRarity's colours | ItemRarity's own left-to-right 3-stop name gradient (the HUD's) |
| D9 | Skins | "<Skin> <Gun>" in the skin's tier | the gun's name in the skin's tier; the gun's name and tier |
| D10 | Tier effects | Rare a shine; Epic / Legendary shine + sparkles + glow, every 3 s | colour only |
| D11 | Lifetime source | a new Showcase field (`Lifetime`, `LifetimeAdd`) from the server | a mirrored Player attribute like `Wins` |
| D12 | Bots' lifetime | the line folds away | "—" |
| D13 | Spots | `Showcase/Top3` parts per map, server random, skip the last | one fixed spot per map; a client-side pick |
| D14 | No spots | today's spawn-pad fallback with a clear-view search | skip the 3D, plates over the overview camera |
| D15 | 2 players | split round the centre | the 3-slot layout with the left empty |
| D16 | YOU | none, as drawn | your name in your ink, as today |
| D17 | Version line | as drawn, static | leave it out |
| D18 | Lifetime wording | "N Lifetime", as drawn | "N Lifetime Splatters" |
| D19 | One splat | "1 Splatter" | "1 Splatters" |
| D20 | Sounds | reuse: jingle, Super Jump landing, LineupPop per plate, XpTick / LevelUp | new sounds |
| D21 | Exit | the plates dry away at l 6.0, then the vote cut | hold until the cut |
| D22 | Case drops (in your video) | not in this plan: no match-end crates exist today | a later feature |
| D23 | The 1st's gold glow (F8) | on | off |

---

## §13 Build outline (on "build it")

- **B0** Studio connected; re-pull and checksum MatchEndShow, Top5PlayersScreen, RoundEnd, ResultsTimeline,
  MatchEndConfig, Lineup, MatchMachine, Types.Match, ProfileSchema, MapConventions (code_map unverified 1). Every push
  checksum-guarded (shared Studio, Rojo / InkSync risk); local copies + `build/CHANGES.md`.
- **B1 Import** the Top3 frame with the figma-roblox-ui-import skill (tree mode) into `StarterGui.UI.Drafts`:
  `Place1..3 { Plate { Drop1..5 }, Title { Place, Name }, Splatters, Lifetime, Using { Label, Weapon } }`, the plate as one
  picture + five droplet pictures, UIGradients for the place words / Lifetime / weapon, FredokaOne sizes × 0.93.
- **B2 Go live** with the roblox-ui-go-live skill: the ScreenGui keeps the name `Top5PlayersScreen` (ScreenPolicy and the
  24-screen counts hold) with `Version = "Top3"`; a dispatcher picks the new `Top3Screen` binder (V2) or today's binder
  (V1 = the rollback; the old template parked as `Drafts.Top5PlayersScreen_Top5`). Same API: Prepare, Render(l),
  GetCardPoints (→ the stand-point anchors), GetResultsButtons. LOBBY and the XP strip move into the new template as they
  are.
- **B3 MatchEndShow "Top3" mode:** resolve `Showcase.Spot` (else the fallback), the formation, 3 puppets built under
  wipe 3, the drop-in (KidAir → KidGround on a scripted fall), the clip schedule (SetEmote Cheer → Victory,
  PlayAction Inspect, SetEmote Wave), the camera push + drift + kick, the plates fed the projected feet every frame, the
  landing VFX through ShotVfx (marker, trail, splash) + a client splat.
- **B4 Server:** `_buildShowcase` adds `Spot` (the pick, with the last-pick memory) and per-entry `Lifetime` /
  `LifetimeAdd` (through MatchEnvironment; the 200 cap and the no-reward rule); `Shared.Types.Match` + the Preview's
  fake Showcase get them. `TopCount` stays 5 so the V1 rollback still has its five.
- **B5 Maps:** MapConventions knows `Showcase`; Tidewater gets its 9 spots (§9 M7, checked with the validator);
  TestingMap 3–5; the Starter maps 1–2 each or the fallback.
- **B6 Config:** `MatchEndConfig.Lineup = "Top3"` (rollback `"Top5"`) and a `Top3` block (Formation, camera poses,
  landing times, order, `SecondSide`, `FirstGlow`, tier effects, low-quality rules).
- **B7 Specs:** new `Top3Screen.spec` (parts, timings, count-ups, tier colours, the bot fold, long-name fit, LOBBY inert
  until ButtonsAt, XP strip) and `Top3Spots.spec`; update MatchEndShow (Top3 mode, placement, fallback, drop-in),
  MatchEndShowcase (Spot + Lifetime), ShowTimeline / RoundEndShow cues, AudioFX.CueMapping, the DeathFlow bind order;
  keep Top5PlayersScreen.spec for V1. Screen count stays 24.
- **B8 Checks:** the UIController DevBridge Scene "Results" with the new fields; an Edit-mode Top3Screen preview; then
  playtests: a rotation round end (`\time 10`), a match-server duel, phone + gamepad, a bot in the top 3, a map without
  spots.
- **B9 Records:** `build/CHANGES.md` (checksums, specs, playtests, what wasn't seen) + `build/rollback.lua`.

---

## §14 The videos

| File | Length | Shows |
|---|---|---|
| `videos/top3_show.mp4` | 11.6 s | the whole new part in place: today's bars end, wipe 3, the reveal on the Alpha stage, the push-in, 3rd → 2nd → 1st drop in with their plates, the count-ups and rarity, LOBBY + XP at +1.2 s, the celebrations and the hold, the vote |
| `videos/top3_plate.mp4` | 15.5 s | one plate at 2× on the frame's own background, step by step (F1–F11), then all three at 1× in landing order (F12) |
| `videos/top3_rarity.mp4` | 13.5 s | the "Using" line for each tier (Common → Legendary) and a Legendary skin on a Common gun ("Koi Ink AK") |
| `videos/top3_spots.mp4` | 21.5 s | Tidewater from above with its 9 spots, the last one skipped, the random pick, the formation (stand points, camera, sight lines), the fly-down and drop-in at the palm planter, then five more spots |
| `videos/top3_players.mp4` | 16.5 s | each player up close: the drop-in, 3rd Wave, 2nd gun twirl, 1st Cheer → Victory, then the hold |
| `videos/top3_cases.mp4` | 27 s | 2 players, 1 player, bots and a long name, a match server's RETURNING TO LOBBY cover, a 4:3 tablet, a 19.5:9 phone |
| `videos/top3_compare.mp4` | 10 s | today's top-5 line-up next to the new Top 3 |

The mock-up is three.js on the real Tidewater (the fp_rework export) with stand-in blocky avatars and names; in game the
puppets are the players' own avatars. No sound.
