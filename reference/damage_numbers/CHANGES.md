# Damage numbers: the "Pop" look from the user's video (2026-11-06)

The user sent a screen recording, `video/reference.mov`, copied from the Desktop (8.3 s, 2940×1834, game at ~17 fps).
Their request: *"Within the Gameplay change the damage indicator to look the exact same way as what is shown within the
video:*
1. *Make sure the font is Fredoka.*
2. *Make sure the size of the text is the same as the video.*
3. *Make sure the damage that gets shown on the screen pops up the same way.*
4. *Make sure there is different colors (White = Base Damage like body shot, Yellow = Critical head shot or anything
   else, and Red = Death/eliminated).*

*If im missing anything else from the video that you see that I didn't include listed above for the damage indication
please include it, but it should be exactly like the video."*

This replaces the 2026-10-28 red "Ink" hit markers (`reference/hit_kill_fx`) as the default. That look and the
2026-10-07 Classic numbers stay behind the switch.

## What the video shows (measured; frames in `full/` and `frames/`, sheets in `sheets/`)

| Thing | Measured | Built |
|---|---|---|
| One number per enemy | A running total (12 → 24 → 36; 36 → 48 → 60 → 84 → 96), the new total written at once (no count-up) | Same; InkShot's running total was already per enemy |
| Font | Bold rounded sans | Fredoka One (`rbxasset://fonts/families/FredokaOne.json`), the user's pick |
| Colour | White #E5E5E5 (229,229,229); yellow #FDC02A (253,192,42), the critical number; kill numbers stay white | White body hit, yellow headshot, red #FF3B3B on the eliminating hit (the user's rule) |
| Edge | A faint dark ring 1–2 px round the digits, no shadow, no gradient | UIStroke, black at 0.62 transparency, 3 % of the text size |
| Size | Anchored in the world: the digits are ~1 stud tall at the enemy (0.95–1.0 against the heads beside them). It grows from ~63 to ~125 px as the camera walks up to it (5.84 → 7.20 s); two enemies at different ranges get different sizes (8.10 s) | `Pop.DigitStuds = 1` at the anchor's depth, kept within 16–120 px at 1080p |
| Where | Above the enemy's head and to the right: 1.1–2.5 studs right, 0.9–1.7 studs up (measured off the head centre) | `Pop.Right = 1.8`, `Pop.Up = 1.5` studs from the head centre, along the camera's right; follows the enemy |
| After a kill | The total stays where the enemy died (the ragdoll flies off, the number doesn't move) | Pinned at the eliminating hit (the chest seen then) |
| Through walls | Drawn over walls (3.04–3.12 s) | Screen overlay: always on top |
| Pop | First appearance: ×1.20 for ~0.11 s, ×1.06 at ~0.12–0.16 s, ×1.0 by ~0.18 s; the first frame ~85 % opaque. Each later hit: ×1.12–1.15 for ~0.1 s, back to ×1.0 by ~0.15 s | First ×1.2, later ×1.15, eliminating ×1.2; held 0.09 s, settled in 0.07 s (ease-out); 0.05 s fade-in from 50 % |
| Life | Stays ~2.4 s after the latest hit (the 96: last hit 0.76 s, full until ~3.2 s), then fades in ~0.3 s while rising (~1 stud, the yellow 96 at 0.00–0.28 s) | Hold 2.4 s, fade 0.3 s, rise 1 stud |

Other damage feedback in the video, already in the game:
- **Enemy flash.** The enemy's whole body turns solid red for ~0.12 s per hit. `TeamOutline` HitColor (255,28,28) does
  this: fill held 0.05 s, faded over 0.15 s. Left as is.
- **Crosshair hit marker.** The crosshair shows a white hit flash. NewCrossHair already has one.
- **No ink shards.** There are none in the video, so the Pop look throws none.

## Code (WIP place)

- `MatchHud.Screens.CombatTextScreen`:
  - the `CombatTextScreen.Pop` table holds every number above;
  - a code-built `PopHit` template (a Frame plus a FredokaOne TextLabel at TextSize 100 with a UIStroke; the `HudPop`
    UIScale sizes it, because TextSize stops at 100);
  - `lookOf` returns "Pop" by default;
  - Pop numbers are pooled apart from template numbers (`takeNumber(..., pop)`);
  - `OnHit` takes a Pop branch (tone, peak, pin on kill);
  - `stepPopNumber` places the number, sizes it in the world, plays the pop, holds and fades it;
  - `Inspect` reports `"<total>:Pop<Tone>"`, the pop scale, and `PopDigits` (digit px at 1080p).
- `StarterGui.UI.CombatTextScreen.Screen.DamageNumbers`: the attribute `Look` changed from "Ink" to "Pop", and
  `LookNote` was updated.
- **Rollback, no code:** set that attribute to `Look = "Ink"` (the 10-28 red ink markers) or `"Classic"`.
- The lobby Test Range dummies keep their own InkHit number (`Showroom.Range.Dummies`). The request was for gameplay.

| Script | before | after |
|---|---|---|
| Client…MatchHud.Screens.CombatTextScreen | 3385503964 (81632 B) | 279782566 (92553 B) |
| Tests Hud["HudScreens.spec"] | 1002468619 | 98323045 (79653 B) |

Two tunings were made after the first build:
- **DigitRatio 0.75 → 0.63.** Roblox's TextSize is the line height (1.21 em). A live test label at TextSize 100 drew
  63 px digits, so the font file's 0.75 per em made the numbers ~16 % too small.
- **The edge** went from 0.62 transparency at 3 % of the size to 0.75 transparency at 2 %. The video's edge is only
  ~10 % darker than the wall behind it (`sheets/compare_font_size.jpg`).

The edits were exact-string `multi_edit`s. The spec was edited with `UpdateSourceAsync` plus plain-find anchors. The
Ink spec cases now set `Look = "Ink"` on their copy.

## Tests (Edit)

- `Hud/HudScreens`: 34 / 0. The 4 new Pop tests:
  - totals and colours, Fredoka, the rollbacks;
  - the pop, hold, fade and rise timings;
  - world size (half as tall twice as far, one stud tall) and the above-right spot;
  - following the enemy, then pinned at the elimination.
- `Hud/`: 605 / 0 (3 skipped). `CrossPlatform/`: 92 / 0. `Lobby`: 962 / 0.
- `Hud/HudScreens` was run again after the two tunings: 34 / 0.

## Live check (2026-11-06 ~23:55–00:10Z, bot duel on Starter1v1, bots frozen; captures in `live/`)

- **A body hit by the test script** (DamageService:ApplyDamage, 12 Body): "12" in #E5E5E5 Fredoka One, above and right
  of the enemy's head. Far away it's small (`live/01_body_12.jpg`); with the bot close it's big
  (`live/02_body_12_close.jpg`): world-sized, like the video.
- **A real sniper headshot kill made during the playtest:** its total "210" is red and stays where the enemy fell
  (`live/03_kill_210_red.jpg`).
- **Not captured live:** the yellow headshot number. The bot kept being killed between my scripted hits: the duel ran
  3-0 and Points rose while I only sent 12-damage hits, so someone was playing in the Studio window. Yellow is covered by
  the spec (`54:PopGold`, #FDC02A) and by `sheets/pop_tones_preview.jpg`, which is drawn with the in-game font, sizes and
  colours.
- **Studio glitch at the start of the first playtest:** the 3D view drew black for about a minute (only the UI showed,
  a neon test part included), then came back by itself. The game was fine (the camera raycast hit the map).
- Console: no errors.
- **Cleanup:** the temporary PT_* scripts and the preview GUI were removed, the shared `.playtest_lock` was released,
  and the LobbyHUD session was told.
- **Owed:** the pop timing against the video in real time (the specs pin the numbers).

### Follow-up 2026-11-07 ~00:04Z: the yellow headshot number seen live

User: "Yes, check it". This was a second bot duel, with the playtest lock held and the LobbyHUD session told.

- **Body then head:** a 12 Body hit then a 30 Head hit on the frozen bot. The live number read "42" in #FDC02A.
- **Repeated headshots:** a server loop then landed 6 Head damage every 1.5 s while the camera was turned onto the bot
  (CameraController AddLook). The capture shows a yellow "88" in Fredoka One above and to the right of the bot's head,
  about 53 studs away, so it is small because it is sized in the world (`live/04_head_88_yellow.jpg` and `_zoom.jpg`).
  Its pixels average (231,181,74), which is #FDC02A blended at the anti-aliased edges.
- The camera kept turning between calls, and Points rose again, so someone was playing in the window again.
- **Cleanup:** the playtest was stopped, the temporary scripts went with it, and the lock was released.

## Follow-up 2026-11-07: stacked, tilted numbers (Fortnite-style)

The user sent Google-image results of Fortnite stacked damage numbers, saved as `stack/reference_stacking.webp`:
*"Change the rotation of the text a little and have the damage stack on top of one another like the image"*. They then
sent a "better image": the "SHOW DAMAGE AMOUNT" thumbnail, with 48 / 105 / 72 / 36 in a diagonal column beside the
enemy. That image arrived inline only and wasn't saved to disk.

This reverses two earlier choices: the per-enemy running total (the user's 2026-10-28 "20, 40, 60", kept in the
2026-11-06 video look) and the video's single number. Rollback: the DamageNumbers attribute `Stack = false` (or
`CombatTextScreen.Pop.Stack = false`) brings the running total back.

| Pop.* | Value | What |
|---|---|---|
| Stack | true | Every hit gets its own number in its hit's colour (white body, yellow head, red elimination) |
| StackUp | -0.6 | The newest number sits at the enemy's shoulder (studs from the head centre), like the 36 at the impact in the image |
| StepUp / StepRight | 1.35 / 0.55 | Each older number sits this many digit heights higher and further right: the image's diagonal; slides in SlideTime 0.08 s |
| StackMax | 5 | Numbers per enemy; the next one fades the oldest out in DropFade 0.12 s |
| Jitter | 0.08 | Digit heights a number may sit off the line |
| Tilt | -8 | Degrees each number is turned (counter-clockwise, rising to the right along the stack) |
| Pool | 24 | Pop numbers at once |

- **Timer:** one timer per stack (Hold 2.4 s after its latest hit, then the fade).
- **Elimination:** the eliminating hit pins the whole stack where the enemy fell.
- **Unchanged:** size (1-stud digits), Fredoka One, colours, pop (×1.2).

| Script | before (11-06 Pop) | after |
|---|---|---|
| Client…CombatTextScreen | 279782566 (92553 B) | 941676550 (97674 B) |
| Tests Hud["HudScreens.spec"] | 98323045 | 543486104 (84771 B) |

**Specs:**
- `Hud/HudScreens` 36 / 0. The earlier Pop cases set `Stack = false` on their copy. The 2 new stacking cases cover:
  - order, slots, tilt and the diagonal; one timer; the switch;
  - StackMax with the oldest dropped, one stack per enemy, and the red elimination pinning the stack.
- `Hud/` 607 / 0 (3 skipped).

**Live (bot duel, 00:15Z; `stack/live_01_far.jpg` + `_zoom.jpg`):** bursts of 12 Body, 12 Body, 30 Head, 12 Body.
- The stack showed, newest at the shoulder, climbing up and to the right: 37 (a real shot from the game window), 12,
  30 (yellow), 12, 12. All five numbers were tilted.
- The bot was ~96 studs away, so the digits sat at the 16 px minimum.
- A closer capture didn't happen: someone was playing in the window, the duel ended, and the game moved on to the
  Gamemodes screen.
- I removed my test scripts and unfroze the bots, then left the playtest running for them. The playtest lock is
  released when that playtest stops.

## Follow-up 2026-11-07: bigger numbers

User: *"Make the text a little bit bigger so a player can see it easier"*.

| Pop.* | Was | Now |
|---|---|---|
| DigitStuds (digit height at the enemy) | 1.0 | 1.3 |
| MinDigit (px at 1080p, far enemies) | 16 | 24 |
| MaxDigit (px at 1080p, up close) | 120 | 150 |

The stack's spacing is measured in digit heights, so it grows with the numbers.

| Script | before | after |
|---|---|---|
| Client…CombatTextScreen | 941676550 (97674 B) | 1137686180 (97834 B) |
| Tests Hud["HudScreens.spec"] | 543486104 | 1202309279 (84940 B) |

- **Specs:** `Hud/HudScreens` 36 / 0. The world-size case now pins 1.3 and 24.
- **Not checked live:** the user was about to play it themselves.

## Follow-up 2026-11-07: right above the shoulder

User, during the size change: *"also change the position of the damage to be show right above the players/enemies
shoulder"*.

- `Pop.Place = "Shoulder"` (new). The newest number's bottom-left corner sits:
  - `Pop.ShoulderGap` (0.1) studs above the top of the enemy's screen-right shoulder, which is
    `CombatTextScreen.ShoulderLift` (0.6) above its Chest attachment;
  - `Pop.ShoulderIn` (0.6) studs out from its middle, so the digits stay clear of the head and never cover a headshot.
- The stack climbs up and to the right from there.
- Rollback: `Place = "AboveRight"`, the earlier spot (Right 1.8 / Up 1.5, or StackUp -0.6 when stacked).

| Script | before (bigger) | after |
|---|---|---|
| Client…CombatTextScreen | 1137686180 | 1061624935 (98908 B) |
| Tests Hud["HudScreens.spec"] | 1202309279 | 1300392685 (85520 B) |

- **Specs:** `Hud/HudScreens` 36 / 0. The world-size case now:
  - measures depth at the shoulder spot;
  - checks the digits' bottom sits on the shoulder's top (not floating high);
  - checks the number is right of the head centre and above it.
- **Live check cut short (00:28Z):** the duel was won ("FINISH!") seconds after it started, before the bot could be
  brought close. Someone was playing in the game window again. I stopped the playtest and released the lock; nothing
  was left behind.
- **Not seen live yet:** the bigger size and the shoulder spot.

## Follow-up 2026-11-07: 3 numbers at most, and the video's size

User, with the same video: *"Have the damage indication be limited to 3 or 4 (So look through it yourself and decide
on how much it should be) Right now it goes on infinity, and it over boards the players screen. Also it seems like the
damage indication is still a little small so look at the video reference again and match the same size as it"*.

**Why it overflowed:** the stack held 5 numbers, and up close the digits were allowed to reach 150 px. Five numbers
1.35 digit heights apart then make a column over 1000 px tall, off the top of the screen. Rapid fire and shotgun
pellets (one number per pellet) refilled it all the time.

**The video's on-screen digit heights (re-measured, at 1080p):**

| Range | Digit height |
|---|---|
| Far enemies | 26–31 px (2.4–2.8 % of the screen) |
| Mid range | 37–39 px (3.4–3.6 %) |
| Near | 53 px |
| Right up close | 74 px at most (6.8 %) |

The game's first-person camera is wider than the video's (80° vertical), so the same world size reads ~17 % smaller.

| Pop.* | Was | Now | Why |
|---|---|---|---|
| StackMax | 5 | **3** | My pick within the user's "3 or 4": the newest plus two older; with merging below, 3 covers a burst without crowding |
| MergeWindow | — | 0.06 s | Hits on one enemy this close together (a shotgun's pellets, a burst) add into its newest number; a headshot in it keeps it yellow |
| StepUp | 1.35 | 1.15 | A tighter column |
| DigitStuds | 1.3 | 1.5 | ~38 px at 25 studs in first person: the video's mid-range size |
| MinDigit | 24 | 30 | The video's far numbers |
| MaxDigit | 150 | 74 | The video's biggest; this is what stops the overflow (a full stack up close is now ~250 px) |

| Script | before | after |
|---|---|---|
| Client…CombatTextScreen | 1061624935 | 1261053753 (100092 B) |
| Tests Hud["HudScreens.spec"] | 1300392685 | 3810920846 (87118 B) |

**Specs:**
- `Hud/HudScreens` 37 / 0. The world-size case now checks each number against its own clamped size and pins
  1.5 / 30 / 74. The cap case spaces its hits 0.1 s apart (0.05 s now merge). New case: a 5-pellet blast with one
  headshot shows a single "40:PopGold", and held fire never shows more than 3.
- `Hud/` 608 / 0 (3 skipped).

**Not checked live:** the user has been playing in Studio.
