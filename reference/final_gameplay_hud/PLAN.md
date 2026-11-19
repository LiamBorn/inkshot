# FinalGameplayHUD motion plan (2026-10-21)

> "Create me another detailed plan for this new Gameplay HUD to locate it its under the Splatoon UI, under the page
> InkShot and its labeled "FinalGameplayHUD" (Include videos of how it'll look). This HUD will replace the current one
> 1. Please Animate, Tween, and add effects to it (Feel free to add ink/gooey effects to it) 2. I didn't add Abilities to
> it, so just use the current abilities set up with the animations, effects, and tweens 3. Use the same tween, Animation,
> and effects to with the weapons 4. Within the announcement make it also show which players are on a kill streak for
> example: it'll only show every 5 kills so, LiamBorn on a 5 kill streak, 10 kill streak, 15, 20 and so on. (Add a little
> unique wording other than kill streak like splat or something) 5. The money earning on the bottom right above the
> abilities (See Video of how to do it, as well as use your own effects for the ink part) 6. For the currency frame, it'll
> only show up when a user gets awarded slime coins 7. On the top right it'll show the players current kills, as well as
> the players kill streak 8. On the clock it'll show the gamemode & clock for how much time is left 9. Make sure the
> points have an effect and animation when a team scores a point 10. On the player list where it shows all the players
> scores, make sure it just shows the top 10 players (The 10th person would be you if your below 10th place) (Make sure
> all the players are labeled from 1-10, unless your below 10th then you'll be ranked whatever place you are in) 11. Make
> sure when an ability is available have it show the same notification like the video reference (Use the video reference
> listed above of how to take inspiration on how to animate, tween, and add effects to it). Make sure all of these buttons
> & frames are animation, have effects, and tweens"

**Built (10-21, evening):** BUILT + LIVE in WIP since 19:08 ("Studio is open, build this entire plan"): the live
`UI.GameplayHUDScreen` is the Final template; rollback `build/lead/rollback.lua`; record `build/CHANGES.md` (sessions,
checksums, suite, playtests, live checks owed).

**Edit (10-27, BUILT + LIVE in WIP since 23:04):** you drew two replacement parts in the new Figma frame
**NewPolishedGameplay** (`1309:12`): the **XP Feed** takes the coin line's place and **NewCrossHair** replaces the
crosshair rig. Their motion, three videos and decisions D31-D42 are in **§16**. You then said "go with the
recommendations and make it live": every ★ pick is built, the live `UI.GameplayHUDScreen` is the FinalV2 template, and
the 10-21 one is parked (rollback `build/polish/rollback.lua`). Record: `build/polish/CHANGES.md`.

**Status (10-21):** every recommended pick is **chosen** (you: "Make the recommended choices in plan and then show me what it
looks like before implementing"). The videos show them all; `videos/final_look.mp4` is the whole HUD with no captions and
`page/art/phone_still.jpg` is the phone layout (D29). Nothing is built yet.

**The frame:** Splatoon UI › InkShot › group **FinalGameplayHUD** `1059:1884` (1920 × 1080). It is the same group the
live Trythis HUD was built from (renamed and redesigned since). The two **Points** splats (`Group 492` 1189:497 lime,
`Group 493` 1189:519 pink) sit on the page above the group, beside the clock; they are part of the design but not
inside the group, so a render of the group alone misses them (`figma/figma_full.png` adds them back).

**The reference video:** `video_ref/reference.mov` (17 s, a Roblox shooter). What this plan takes from it
(`video_ref/sheets/` holds the frame sheets):
- money lines: a big line slides in, its amount **counts up** (≈ 0.25 s, ease-out) as each bonus line drops in on top of
  the bonus stack; lines fade bottom-up after ≈ 2.5 s;
- the currency pill: the number turns **yellow and counts up** (≈ 0.25 s) when coins arrive, then turns white;
- announcements: white bold italic words on a **dark brush stroke**, popping in (×1.1 → 1), replaced instantly by the next;
- the ability notification: an **icon in a dark circle + "Radar activated!"** on the brush stroke;
- the "5 Streak!" **medal** popping in (×1.3 → 1) for your own streak; the top-right counter (kills + "5 Streak");
- the ranked player row (trophy on 1st, "2nd", "3rd", a small marker over you).

**Live code facts** come from `code_map/MAP.md`. Studio was closed while it was written, so it reads the newest local
copies (10-13 to 10-21); re-check its "Unverified" list before building.

## Your 11 points, and where each one is

| # | You asked | Where in this plan | Video |
|---|---|---|---|
| 1 | Animate, tween and add effects to everything; ink / goo welcome | §2 (the shared goo kit) + every part's table | all |
| 2 | Use the current abilities, with their current cooldown and animation | §10: the ability row exactly as live: today's 10 s liquid cooldown and today's motion (your 10-21 follow-up) | `final_abilities.mp4` |
| 3 | The same motion as the weapons | §10: the gun cards keep their live motion too, so both rows move as they do today | `final_abilities.mp4` |
| 4 | Announce players' streaks every 5 splats, with your own wording | §7 N4: "**LIAMBORN IS ON A 5 SPLAT STREAK**" on the Figma Announcement plate (your sample says KILL; point 4's "splat" is kept, D9) | `final_streaks.mp4` |
| 5 | Money earned above the abilities, like the video, with ink | §8 M1-M8: the orange goo plate, count-up, bonus lines (no drips) | `final_coins.mp4` |
| 6 | Currency pill only when coins are awarded | §9 B1-B5: hidden at rest, slides in with the coins, leaves 3.5 s later | `final_coins.mp4` |
| 7 | Top right: your kills and your streak | §6 K1-K6 (the Tag Counter) | `final_streaks.mp4` |
| 8 | The clock shows the mode and the time left | §3 C1-C6 | `final_top.mp4` |
| 9 | Points animate when a team scores | §4 S1-S5 | `final_top.mp4` |
| 10 | Top 10 only; you as the 10th with your real place when you're lower | §5 R1-R9 | `final_top.mp4` |
| 11 | Ability available → the video's notification | §7 N8: "<icon> Tidal Slam ready! [X]" on the orange goo plate behind the "Splatted" line, when the lock ends | `final_abilities.mp4`, `final_intro.mp4` |

## Videos (`videos/`)

| File | Length | Shows |
|---|---|---|
| `final_intro.mp4` | 8.5 s | match start: everything lands; your splat (coins, Points, feed); their splat; the special's spawn lock ends → **Tidal Slam ready!** |
| `final_top.mp4` | 21 s | the clock + mode, both Points splats scoring, a tie, your lead, a new 1st (trophy jump), **you as 13th on the 10th card** then climbing in, the last seconds with the countdown ring, a tie → **OVERTIME** (1.25× zoom) |
| `final_streaks.mp4` | 18 s | the tag counter, **EVA_COOKIE24 IS ON A 5 SPLAT STREAK** on the Figma plate, your own 5, **PINK TOOK YOUR FLAG!**, your streak sinking away, a 10 streak, **EVA_COOKIE24 TOOK 1ST!** (1.12× zoom) |
| `final_coins.mp4` | 15.5 s | a splat paying coins (goo plate, count-up, Headshot bonus), coins flying to the currency pill, an assist pushing the line into history, Headshot + Dominating stacking, leaving, the pill sliding out (1.45× zoom) |
| `final_abilities.mp4` | 19 s | the ability row exactly as live: landing, the spawn lock ending (**Tidal Slam ready!**), using X and G (the live 10 s liquid cooldown), a refused press, Z = SOON, the gun cards switching, both ready again (1.3× zoom) |
| `final_feed.mp4` | 13 s | the kill feed in its new place (bottom left, above the HP bar): rows wiping in, your gold row, your red row, the stack, rows leaving (1.9× zoom) |
| `final_match.mp4` | 24 s | everything together through a short fight and the last 10 s |
| `final_look.mp4` | 24 s | **the final look**: the same round at full size with no captions, every pick as chosen |
| `polish_final.mp4` | 26 s | **10-27, the finished look**: today's live HUD with the **XP Feed** and **NewCrossHair**, every recommended pick (D31-D42), a full round at full size, no captions (§16); the phone still is `page/art/phone_still_polish.jpg` |
| `polish_crosshair.mp4` | 17.5 s | 10-27: NewCrossHair at 2×: landing, firing, hits, a headshot, your splat, an enemy under the aim, aiming, squid, the shotgun |
| `polish_xp_feed.mp4` | 13.5 s | 10-27: the XP Feed at 1.45×: a splat, a headshot splat, an assist, a 3-splat streak with Dominating, the 4-line limit, leaving, the pill |

`shots/still_figma.jpg` is a still of the whole HUD at rest next to `figma/figma_full.png` (the frame as drawn).

## Final look (every pick chosen, 10-21)

- **PC:** `videos/final_look.mp4`: a 24 s round at 1920 × 1080 with no captions or zoom. The match start, two of your splats
  with coins, your 5 splat streak on the announcement plate, Tidal Slam ready, their comeback, a new 1st and the last 10 s.
- **Phone (D29):** `page/art/phone_still.jpg`: the same moment on a 19.5:9 phone (844 × 390 pt), drawn as the game would lay
  it out. The HUD is fit to the phone's height (2338 × 1080 HUD px), so each part keeps its own edge: left parts stay,
  centre parts stay centred and right parts move to the right edge. On top of that:
  - the top 10 shows the **top 5 + you** (6 cards);
  - the coin feed shows its **main line only**;
  - the abilities and the gun row sit at **today's touch spots** (`TouchAbilities` (0.5, 0.79) and `TouchSlots` (0.5, 0.925),
    bottom centre); the key hints and the gun name hide, as today;
  - the kill feed sits at its touch spot today, **top right** under the tag counter (the bottom left is the move stick's);
  - the currency pill rises to y 420 on the right edge, clear of the touch buttons, and the version line goes under the HP bar;
  - the touch buttons are today's (MobileController / TouchConfig), drawn simply: FIRE, SQUID, JUMP, BOMB, SPECIAL (lit when
    ready), RELOAD, ZOOM, MELEE and SLIDE bottom right; the move stick bottom left; SETTINGS and INSPECT beside the map card,
    EMOTE and BOARD under it. One touch unit is 1.42 HUD px on this phone.
- **Team inks (D25):** the preview uses lime and pink; in the game every ink part takes the match palette's colours.

## 1. Your earlier picks this plan keeps, and what the new frame changes

Checked against my notes before writing (owner-picks rule):

**Kept:**
- The gun cards exactly as live (Cards: 115 / 144 px, no titles, bigger diagonal guns, faded idle guns; 10-19 / 10-20).
- The ability row exactly as live: its 10 s liquid cooldown and its motion, your 10-16 pick (no splash, rings or
  droplets), re-confirmed 10-21.
- The weapon name left of the cards with its blurred glow (10-19).
- The HP bar at the size and spot you set on 10-18 (bottom left).
- The ink arc and the live crosshair rig (10-16 / 10-19).
- Key hints as live: Settings shows **K**, because S walks you backward (10-19 D22). The frame still says S.
- Kill feed font **FredokaOne** (your 10-19 fix). The new frame draws the feed in Nunito ExtraBold; that is D2.
- A gold row for your splat and a red row for your elimination (10-16 D25). The new frame draws them as dark rows; that is D3.
- The clock turns yellow at 1:00 and red in the last 10 s, with the live ×1.22 kick.
- Reduce Motion stays ignored game-wide (10-12).
- Call-outs (GO!, 1 MINUTE LEFT!, your Double Splat banners, QUEST COMPLETE!) keep working (your Trythis keep-list).

**Changed by the new frame (you drew these):**
- The announcement is the page's **Announcement** group as drawn (`1213:823`, redrawn 10-21): the coin line's orange goo
  plate at 685 × 99 with one outlined line in capitals, at its Figma size, with coloured names and numbers (you, 10-21).
- The **Points splats come back** beside the clock. The Trythis plan had replaced them with score pills and a tug-of-war
  meter (10-19); the pills, the meter and the **Leading!** badge go (D8).
- The player list becomes **one ranked row of the top 10** (both teams, ink splat cards, trophy on 1st), not 10 + 10 cards
  with HP bars.
- The **map moves to the top left** (it sat on top of the HP bar since 10-19 D8). The **kill feed moves to the bottom left**
  (it was top right).
- New: the **tag counter** (top right), the **coin feed** above the abilities, the **currency pill**, the announcement line.

**Reversed with your permission in this request:** on 10-16 you asked for **no added slime** (no droplets, no goo).
Today you invited ink / goo effects, so this plan adds them (drips, sprays, jelly wobble). They sit behind one template
attribute, `GooFx`, so the flat look is one switch away (D26).

## 2. Motion rules and the goo kit (shared by every part)

- Everything is frame-stepped in the binders, as the live HUD is today (no TweenService). Entrances play on match start
  and first deploy (HudMotion's intro), a shorter one on respawn (Reland); feedback plays in real time.
- Positions move on critically damped springs (no wobble); pops have one overshoot of at most ×1.3; UI moves take
  0.12 to 0.45 s. All sizes are design px at 1920 × 1080.
- **Team inks come from the match palette**, never fixed lime / pink: every ink part is an InkTint picture (grey shading +
  white gloss, the Trythis method) painted with the team colour at runtime (D25).
- **The goo kit** (one small module, e.g. `MatchHud.HudGoo`, used by every new part; off with `GooFx = false`). It is
  not used on the ability row or the gun cards, which stay as live (§10):
  - **Splat-on:** the game's InkSplat Splat preset at 1/2.4 speed (×0.2 → 1.12 → 1 with a small turn).
  - **Spray:** 3-9 droplets thrown from a point (InkSplat.drops), in the part's ink with a dark edge, falling with gravity.
  - **Drip:** a drop swells on a bottom edge (0.28 s), stretches, lets go and falls (≈ 0.4 s), leaving a short neck.
  - **Jelly:** a squash that wobbles out: ×1.14 wide / ×0.88 tall, 3.2 Hz, gone in ≈ 0.6 s.
  - **Wiggle giggle, calmed** (you, 10-21: the wiggle on the three orange goo plates "Only when it pops up", then "Reduce
    the amount of motion … make it so that the text moves with the bar", for the announcement, the ability banner and the
    "Splatted" coin line): each plate **moves as one unit with its words** (and the banner's icon and key cap, the coin
    line's coin and amount): a gentle pop (×0.7 → 1.04 → 1, no turn, 0.44 s), then a small wiggle as it lands (×1.02 /
    ×0.96 with a 1.6° tilt, settled in ≈ 0.6 s). The droplets nudge out from under it, the words fade in (no slide), the
    icon and coin make a small pop (no spin). Only the plate stretches for a long line. Not on a bonus pulse, while
    holding or on the way out (the dry-away takes the words with it).
  - **Ink ring:** a ring grows ×0.5 → ×1.0 and fades (0.4 s). **Sparkle:** a 4-point star, 0.45 s.
  - **Count-up:** numbers ease to their new value (outCubic) with a short white smear behind the digits.
- **Corner radii (read from the frame, 2026-10-21):** every slanted panel has **10 px** on each corner: the Clock, the
  Tag Counter (kill streak), the Currency pill (coins), each Kill Feed strip and its gloss, and the M MAP plate (Figma
  stores it as a vertex radius on the vector, so the corners are round even on the slanted sides). The key caps and the
  gun cards' key badges use **5 px** (as live). The map is a circle (112.3 px radius), and the card wells are round.
  The glosses and the shine sweeps stay inside the rounded shapes.

## 2b. Sizes, matched to your reference screenshot (10-21)

> "Now scale all or down the buttons to make it look like it takes up the same amount of space as what it shows in the image"

Each part's footprint in your screenshot (`video_ref/reference_screenshot_2026-10-21.webp`, 2000 × 1253, normalised to
1920 × 1080 by screen area, ×0.91) over its Figma size. Each part shrinks toward its own anchor, so it stays where the
frame puts it. `page/art/scale_compare.jpg` shows the two side by side.

| Part | In the screenshot (normalised) | Figma size | Scale | Anchor |
|---|---|---|---|---|
| Clock + mode, and the Points splats beside it | 243 × 109 | 256 × 123 | **×0.9** | top centre (960, 10) |
| Top 10 cards | avatar circles ~73 px, 84 px apart | splats ~89 px, 89 px apart | **×0.85** | their top edge, 12 px under the Points splats |
| Announcement plate | kept at its Figma size (you, 10-21: "see figma on how big it should be") | 685 × 99, line 24.4 px | **×1** | its top on the top 10's bottom edge (y 253; 285 in the frame) |
| Coin feed (plate + lines) | 255 × 205 | 354 × 246 | **×0.8** | its bottom centre (961, 842), above the abilities |
| Ability-ready pop-up | (same look as the coin line) | 354 × 89 | **×0.8** | centre (960, 452) |
| Currency pill | 247 × 50 | 275 × 65 | **×0.85** | its right edge (1887, 540) |
| Kill feed rows | ~27 px tall, 35 px apart | 30.7 px, 35.7 apart | **×0.92** | bottom left (41, 961), above the HP bar |
| Kill Streak counter | 186 × 69 (icon 64) | 187 × 56 (icon 65) | ×1 | — |
| Ability slots | ~137 px | 137.5 px (live) | ×1 | — |
| Map, gun cards, key hints, HP bar | not in the screenshot | live | ×1 | — |

## 3. Clock + mode (Figma `Timer` 1189:325) — point 8

As drawn: a dark trapezoid panel (256 × 123, #08080B at 94 %, **10 px corners**), the time in Fredoka 53.6 px, the mode ("TDM") in 25.4 px
with the target icon after it.

| # | Moment | Motion |
|---|---|---|
| C1 | Match start | The panel drops 150 px (outBack 0.45 s). The mode stamps in (×1.6 → 1, 0.18 s, +0.25 s) and its icon spins once (0.5 s). |
| C2 | Each second | Only the digits that change roll: the old ones slide up 34 px and fade, the new ones rise in (0.2 s). |
| C3 | 1:00 and 0:30 | The time turns yellow #FFE240 at 1:00, with the live kick (×1.22 over 0.28 s) at 1:00 and 0:30. |
| C4 | Last 10 s | Red #FF4B4B with a kick every second. The panel's edge glows red and fades each second; the mode icon wobbles ±14°. The countdown ring moves into the announcement spot (D23). |
| C5 | Overtime (tied at 0:00) | The mode flips (0.22 s vertical flip) to **OVERTIME** in yellow and the clock counts up from **+0:00** (D22). |
| C6 | The mode text | `ModeCatalog.ShortName`: **TDM**, **CTF**, **FFA** (and Duel / Gun Game when they come back). Format "01:51" as drawn (D21). |

## 4. Points splats (page `Group 492` / `Group 493`) — point 9

Your team's splat on the left in your ink (the live rule), theirs on the right. "Points" (30 px) and the score (35 px),
both turned 7° like the drawing, with the four droplets around each splat.

| # | Moment | Motion |
|---|---|---|
| S1 | Match start | Each splat slides out from under the clock (120 px) while it splats on (Splat preset, 1/2.4 speed). "Points" stamps in (×1.5 → 1) and the score counts up from 0 (0.5 s). |
| S2 | A team scores | Its splat **jelly-squashes** (×1.14 / ×0.88, wobbling out) and flashes bright for 0.18 s. Its number rolls up (old up and out, new in, 0.18 s) and **punches ×1.38 with a ±4° wobble** (the 10-16 look). It **throws 4 big drops and sprays 8 small ones** in its ink, and **3 drips** slide off its bottom edge and fall. |
| S3 | Leading | The leading team's splat grows to ×1.06 (0.3 s) and **breathes** (±2 %, one way wide while the other way tall, every 2.4 s). It replaces the Leading! badge (D8). |
| S4 | Lead change / tie | The old leader eases back to ×1 while the new one grows; on a tie both sit at ×1. |
| S5 | Respawn / map open | No reland on a respawn (like the top bar today); the splats hide while the big map is open (live rule). |

What it reads: `Store.Match.TeamScores` (MatchScoreUpdated): TDM = team splats (to 100), CTF = captures (to 10). The old
`stepPoints` code in GameplayHUDNew (squash, drops, spray, punch) is still in the module and is the starting point.

## 5. Top 10 (Figma `Leaderboard` 1189:353) — point 10

One row of up to 10 **ink splat cards**, any team, centred under the clock. Each card: the splat in its player's team ink,
the avatar in the well, the kill count in the team colour (38.7 px on 1st, 31.3 px on the rest), a **trophy on 1st** and
"2nd" … "10th" on the others (25.5 px, white, dark edge). The 1st card is bigger (136 vs 118 px).

**Who is shown (your rule):** everyone sorted (D6: kills, then fewer deaths, then assists, then name — today's roster
order); the top 10 get cards. **If you are below 10th, the 10th card is you, labelled with your real place** ("13th",
"14th"). A 5 v 5 shows all 10; fewer players show fewer cards, still centred. Your rank label is yellow and a small yellow
▼ bobs over your card (D7).

| # | Moment | Motion |
|---|---|---|
| R1 | Match start | Cards pop in from 1st outward (0 → 1.18 → 1, 0.28 s each, 0.05 s apart); each rank label pops after its card. The trophy drops onto the 1st card (outBack, +0.3 s). |
| R2 | A splat | The killer's card punches ×1.12 and its kill count pops ×1.35, with a spray of 4 droplets in its ink. |
| R3 | Rank change | Cards slide to their new places on a spring (k 170, c 26, ≈ 0.35 s); a card moving up **hops 7 px**. Its rank label flips (0.2 s) to the new place. |
| R4 | A new 1st | The trophy **jumps in an arc** (0.45 s, a full turn) to the new leader's card, lands with a bump and two sparkles. The announcement says "<NAME> TOOK 1ST!" (N7). |
| R5 | You drop below 10th / climb back | The 10th card turns into you with your place; climbing back in, your card slides to its rank and the real 10th takes the last card. |
| R6 | Splatted | The card greys out (0.2 s, after a 0.12 s beat), shrinks to ×0.86, droops 7° and an ✕ stamps over the well (1.7 → 1) (live). |
| R7 | Respawn | Colour comes back, the card pops 0.86 → 1.16 → 1 and an ink ring grows out of the well (live). |
| R8 | Joins / leaves | A new card pops in at its place; a leaving card dries away (shrinks 15 % and fades). |
| R9 | Phones | D29: the top 5 + you on small screens. |

Data: `store:Participants()` (bots included) sorted with `KillBarModel.before`; `Kills`, `Deaths`, `Assists`, `Alive`,
`AvatarUserId` per entry (all in the Store today).

## 6. Tag counter (Figma `Tag Counter` 1189:339) — point 7

Top right, as drawn: the target icon (65 px, a white line over a dark outline, drop shadow), your kills (39.7 px white)
and "**2 Streak**" (22.9 px, yellow #FFDE36) on a dark slanted panel with **10 px corners** and a 10 % top gloss.

| # | Moment | Motion |
|---|---|---|
| K1 | Match start | It slides in from the right edge (300 px, outBack 0.4 s); the icon spins in (−180° → 0); the kills count up. |
| K2 | You splat someone | The kills roll up (0.2 s) and punch ×1.3; the icon **kicks a quarter turn** (outBack 0.35 s) and pops ×1.2; the streak line rolls to the new number and pops ×1.25. |
| K3 | Every 5th splat in a row | The streak line flashes white → gold and pops ×1.35, a **white shine crosses the panel** and two sparkles twinkle (no drips or falling droplets: you, 10-21), and the announcement shows your streak (N5). |
| K4 | You're splatted | The streak line sinks 8 px and fades (0.5 s), then it reads "0 Streak" at half strength. No drips (you, 10-21). |
| K5 | 0 streak | "0 Streak" at 50 % until your next splat. |
| K6 | Map open / touch | Hidden while the big map is open; on touch it stays top right, ×0.85. |

Data: your `Kills` (record attribute) and your streak (D11).

## 7. Announcements (Figma `Announcement` 1213:823, a page overlay) — points 4 and 11

> "Change the announcement to have it look like the "Ability" notification see figma on how big it should be its also
> labeled as "announcement"" (10-21)

**Event line (lane A):** exactly the page's **Announcement** group (`1213:823`, at 624, 285, 685 × 99 over the frame). You
redrew it on 10-21 in place of the text-only `1209:821`, and it keeps its Figma size (§2b):
- the coin line's **orange goo plate** (`Group 516`: outline, body, bar, waves, bar line, gloss, and 5 droplets under it),
  stretched as you drew it (×1.935 wide, ×1.112 tall);
- one line on the plate's bar, **in capitals**: Fredoka Bold 24.4 px, white, 0.54 px spacing, a 2 px outside outline
  #0A0A12 and a hard shadow 1.5 px down (90 %), centred on the bar (25 px right of the plate's middle, as drawn);
- nothing else on it: no tier word, medal or trophy (none in the drawing); its words take colours (below);
- its top edge on the top 10's bottom edge, as drawn (y 285 in the frame; y 253 here, with the top 10 at ×0.85);
- a longer line shrinks to 19.5 px, then the plate stretches sideways from its middle, so a 20-letter name still fits.

It is today's `Callout` spot, so the live call-outs and your KillBanner keep sharing it (one at a time).

**Colours (you, 10-21):** "Add some color to the announcement, and notifications". Every line keeps its dark outline; the
coloured words are:
- a **player's name** in their team's ink (from the match palette, D25; lime #A2F00C / pink #FD3AE4 here), yours too;
- a **team word** (PINK, LIME …) in that team's ink, and **YOUR FLAG** in your team's ink;
- the **numbers that count** in yellow #FFDE36 (the tag counter's streak yellow): the streak (5, 10 …) and **1ST**;
- an **ability's name** in its rarity's **name gradient** (left to right: bright, deep, bright), with a ring of the tier's ink
  round its icon. These are the game's own rarity looks (`Shared/Config/ItemRarity`, your Figma "Rarities" in
  LoadoutSelect 1015:297): Common #FFFFFF → #9C9C9C → #E0E0E0 · Uncommon #70FF91 → #00BC2C · Rare #6EFFF3 → #0095FF ·
  Epic #FF00EE → #9900FF · Legendary #FFEA00 → #FF8000 (rings #DEE2EA · #3EE866 · #2CAAFF · #C428FF · #FFB000). Tidal
  Slam is Rare, Ink Grenade Common, Rain Cloud Uncommon;
- on the coin line, the **splatted player's name** in their team's ink ("Splatted **bot_jeams**!");
- everything else stays white.

| # | Moment | Motion |
|---|---|---|
| N1 | A line arrives | The **calmed wiggle giggle** (§2; you, 10-21): the plate and its words **move as one**: a gentle pop (×0.7 → 1.04 → 1, no turn) and a small wiggle as it lands (a 1.6° tilt, settled in ≈ 0.6 s); the droplets nudge out from under it (no drips); the words fade in on the plate. |
| N2 | Holding | 2.2 s (flag events 2.4 s). |
| N3 | Leaving | The plate **dries away** with its words (shrinks 15 % and fades, 0.26 s). |
| N4 | Splat streaks — **every player, every 5 splats** | "**EVA_COOKIE24 IS ON A 5 SPLAT STREAK**": your Figma sentence with point 4's word, splat (the sample says KILL; D9), with **the name in their team's ink and the number in yellow** (you, 10-21). 10, 15, 20 … read the same with the number. |
| N5 | Your own streak | The same plate with your name; the tag counter carries your celebration (K3: gold flash, shine, sparkles) (D10). |
| N6 | Tier words | Off: the drawing has no room for them (D9). |
| N7 | A new 1st | "**OTTOLU12 TOOK 1ST!**" (the name in their team's ink, **1ST** in yellow) while the trophy jumps across the cards (R4). At most one every 6 s (D12). |
| N8 | **Ability ready (lane B)** — point 11 | The video's notification on the **"Splatted" background** (you, 10-21): the ability's **icon in a dark circle** with a ring in its **rarity's ink**, "**Tidal Slam ready!**" (26 px, the coin line's outlined words; the ability's name in its **rarity's name gradient**, you, 10-21) and the key cap **[X]**, on the coin line's **orange goo plate** (Figma `Group 516`). Plate, icon, words and key **move as one** with the announcement's **calmed wiggle giggle** (§2; you, 10-21) and its droplets nudge out (no drips); the icon and key make a small pop (×0.85 → 1.05 → 1, no spin), the words fade in (no slide). It holds 1.7 s, then it all dries away together (shrinks 15 % and fades). A longer line stretches the plate. Its row is 20 px under today's SpecialPrompt pill (y 452), which it replaces (D14). |
| N9 | Flag events (CTF) | "**PINK TOOK YOUR FLAG!**" on the same plate: **PINK** in pink, **YOUR FLAG** in your team's ink (you, 10-21). Also "… DROPPED YOUR FLAG!", "YOUR FLAG IS BACK!", "… CAPTURED YOUR FLAG!": today's TeamCallout texts in capitals. |

**Queue rules:** one line at a time. Priority: flag events > your streak > other streaks = new 1st. A higher (or equal)
line that arrives after the current one has shown 0.8 s cuts it short; others wait (3 at most, dropped after 5 s).
During the last-10-s countdown the line waits, except flag events (D23). The countdown ring and the plate share the
spot: the ring waits while a line is up and comes back once it has dried away. Ability banners have their own row (lane B), so
they never wait behind an event; a newer banner cuts an older one short.

Data:
- streaks: D11;
- flags: the CTF `Notify` banners (`FlagTaken` / `FlagDropped` / `FlagReturned` / `FlagCaptured`, with `TeamId`);
- 1st: the top-10 order;
- ability ready: a lock ending (`SpecialLockedUntil` / `GrenadeLockedUntil`, the live `ReadyAt`).

## 8. Coin feed (Figma `Points Feed` 1189:446) — point 5

> 10-27: this is the line your new frame drops. Once you approve, the **XP Feed** (§16) takes its place (D31); the
> currency pill (§9) and the flying coins stay.

Bottom centre, right above the ability row, as drawn but raised 60 px (D15). The newest reward is the **big line on the
orange goo plate** (`Group 516`: body, bar, waves, gloss, 5 droplets, the coin) with its amount (38.7 px yellow) and
reason (24.4 px white). Its **bonus lines** sit under it (smaller coin, 26.8 px amount, 16.4 px reason), and the two
previous rewards fade below them at 42 % and 22 % (as drawn).

Today's payouts (all lines of one splat arrive together; the HUD staggers them 0.35 s so they stack like the video):
**Splat 5** ("Splatted Eva_cookie24!"), **Headshot +3**, **Dominating +5** (the 3rd splat in a row), **Assist 3**
(D16, D17).

| # | Moment | Motion |
|---|---|---|
| M1 | A reward arrives | The plate and its line **move as one** with the **calmed wiggle giggle** (§2; you, 10-21): a gentle pop, a small wiggle as it lands; its 5 droplets nudge out (no drips, you, 10-21). The coin makes a small pop (no spin); the **amount counts up** from 0 (0.28 s) with a white smear behind it; the reason fades in, the splatted player's name in their team's ink (you, 10-21). |
| M2 | A bonus for the same splat | A bonus line **drops in on top** of the bonus stack (from −14 px, pop ×1.15, its coin spins once); older bonus lines step down. The big amount **counts up to the new total** and punches ×1.08; the plate and its line pulse ×1.05 together. |
| M3 | A new reward while one shows | The current one shrinks into the **history lines** (×1.4 → 1, fading to 42 %, then 22 % for the one before); the new one splats on. |
| M4 | Leaving (3 s after its last coin) | Bonus lines fade **bottom-up** (0.12 s apart, like the video); then the plate **dries** with its line: they shrink 15 % and fade together; the history lines go 0.5 s later. |
| M5 | **Coins fly** | 3-6 coins arc from the line's coin to the currency pill (0.55 s, 0.06 s apart, spinning, growing); each one landing bumps the pill's coin (D20). |
| M6 | Limits | At most 4 bonus lines and 2 history lines. |
| M7 | Map open | Hidden while the big map is open (live rule). |

Data: MatchHud's existing `OnReward(lines, now)` (KillRewards: Splat / Headshot / Dominating / Assist), the same entry
point the live coin feed uses. Today's "[+5 Coins] Kill" lines retire.

## 9. Currency pill (Figma `Group 518` › `Currency` 1193:774) — point 6

Right side (1616-1891 × 507-572), as drawn: the coin in a dark circle, the balance (34.3 px) on a dark slanted panel
with **10 px corners**.

| # | Moment | Motion |
|---|---|---|
| B1 | At rest | **Hidden** (off the right edge). |
| B2 | Coins are earned | It **slides in** from the right (320 px, outBack 0.4 s) as the coins start flying; a shine crosses its panel. |
| B3 | Coins land | The balance **counts up in yellow** (0.5 s, the video's look), then turns white with a ×1.12 pop. The coin spins while it counts and bumps ×1.18 as each flying coin lands. |
| B4 | Leaving | **3.5 s after its count ends** it slides back out (inBack 0.35 s). |
| B5 | Quest coins | A quest completed mid-match pays for real (250 / 500 / 1000); the pill shows it the same way. |

What the number is (D18): your profile's `Currency` (`store.Profile`) **plus the coins this round has earned so far**.
Kill coins are still paid at match end, as today; the pill shows them as you earn them, so the match-end number agrees.

## 10. Abilities (kept exactly as live) — points 2, 3 and 11

> 2026-10-21 (you): "For the Abilities use the previous cooldown, and using animation as what it currently shows within
> the game for the new plan"

The ability row stays **exactly as it is in the game today**: `Screen.Abilities` (x 718.5-1173.5, y 883.5-1021), the
110 px slot design grown ×1.25 (137.5 px).
- **X** = your special (Tidal Slam / Ink Tempest): locked 10 s after a use and 5 s after a spawn.
- **G** = your grenade: locked 10 s.
- **Z** = Rain Cloud: **SOON**.

Its cooldown and motion are your 10-16 picks (GameplayHUDNew plan §4: "Remove this effect from the Abilities … Make sure
to keep the liquid effect from the cooldown"), unchanged: no splash, no rings, no droplets.

| # | Moment | Motion (live) |
|---|---|---|
| A1 | Match start / respawn | The slots land with the HUD's entrance: Ability1-3 at 0.64 / 0.72 / 0.80 s after the cue, growing from ×0.15 with a small alternating turn; the key letters pop at 0.86 s. A respawn lands them again (0.16 / 0.26 / 0.35 s). |
| A2 | Use | A small press (0.93 → 1.06 → 1). **Dark liquid floods the slot in 0.18 s** and shows **10**. |
| A3 | Cooling | The liquid level is the time left ÷ 10 × the slot height, with a **wavy, sloshing surface** (1.3 px idle, +4.5 at the use, +2.2 on each second) and **three bubbles** rising. The number stamps every second (10, 9, … 1). The icon is hidden, the key letter dims to 45 % and the name to 35 %. |
| A4 | Pressed while cooling, or Z (SOON) | The slot **shakes ±7 px for 0.32 s** and the **number flashes red**; nothing fires. The G key hint shakes with it. |
| A5 | Ready | The last of the liquid drains, the **icon stamps back with a light shine**, the name brightens and the slot gives a small punch. |
| A6 | Icons and names | The icons are oversized (126 × 116 in the 110 px design) and poke out over the top; the key letter stays on top and only the liquid is clipped to the slot. The names are in their rarity: Tidal Slam Rare, Ink Tempest Epic, Ink Grenade Common. |

**The only new thing here is the ready banner** (N8, point 11): when X or G comes off its lock, "Tidal Slam ready!" /
"Ink Grenade ready!" shows in its own row above the crosshair (the reference video's notification). It replaces today's
"Special Ability! Press X" pill. Nothing on the slots changes.

**The gun cards** also stay exactly as live (W1-W9 from the Trythis plan, with your 10-19 / 10-20 fixes), so both rows
move as they do in the game today. The video ends with them switching.

## 11. Kill feed (Figma `Kill Feed` 1189:471) — bottom left

As drawn: slanted dark strips (#08080B at 88 %, 1 px black edge, top gloss, **10 px corners**), "Attacker » Victim" with the double-chevron
arrow and no gun picture (D5). Placed **just above the HP bar**, newest at the bottom (D1, D4), 35.7 px apart.

| # | Moment | Motion |
|---|---|---|
| F1 | New row | The strip wipes in from the left edge (0.2 s); the attacker slides 24 px; the » pops (0 → 1.3 → 1); the victim stamps in (1.35 → 1); one white shine crosses the row 0.12 s later. |
| F2 | Stack | Older rows step up on a spring; at most 5 rows (a 6th pushes the oldest out). |
| F3 | Leaving | 8 s after it arrives, a row slides 44 px left and fades (0.3 s). |
| F4 | Your splat / your elimination | Gold strip (dark names, gold glow) / red strip (white names), both popping ×1.08 at 0.2 s (your 10-16 pick, D3). Other names in their team ink; your name yellow. |
| F5 | Map open | Hidden (live rule). |

Today's StripFeed is fixed to the top right (right edge 1889.7, first row 217, newest on top), so it needs anchor
options: left / bottom anchor, an upward step, left alignment and a mirrored wipe / exit (B5 below).

## 12. Map, HP bar, key hints, crosshair, version (kept or moved)

- **Map:** moves to the top left as drawn (the round 232 px map, live paint, player-centred). Its live motion stays
  (P1 springs in with a clockwise sweep; P7 the big-map fly). The **M MAP** hint becomes the frame's dark plate (10 px corners) with a round
  M key: the plate slides out from behind the circle on the intro, and the key sinks on M (HudKeycaps). The touch MAP
  button follows it (`TouchPosition`).
- **HP bar:** unchanged (bottom left).
- **Key hints:** unchanged (Settings K · Leaderboard TAB · Grenade G · Lobby L).
- **Crosshair + ink arc:** unchanged on 10-21. On 10-27 you drew **NewCrossHair** to replace the crosshair rig (§16,
  D38-D41); the ink arc stays as it is.
- **Version line:** unchanged ("v… (BETA) • <country> • <ping>ms", the frame's text is the live one).

## 13. Decisions: all chosen (you, 10-21: "Make the recommended choices in plan")

| # | Question | ✓ Chosen (the recommendation) | Not chosen |
|---|---|---|---|
| D1 | Bottom-left layout (the frame puts the kill feed where the HP bar is) | The HP bar stays (your 10-18 spot); the kill feed sits just above it; the map goes top left | The feed exactly as drawn and the HP bar moves up beside it |
| D2 | Kill feed font | FredokaOne (your 10-19 fix) | Nunito ExtraBold as drawn |
| D3 | Kill feed colours | Team inks, you in yellow; gold / red rows for your splats / deaths (10-16 D25) | As drawn: dark rows, cyan and pink-red names, you in yellow italic |
| D4 | Feed order | Newest at the bottom, next to the HP bar | Newest on top |
| D5 | Gun picture in a row | As drawn: names and » only | Keep the gun sketch between the names |
| D6 | Top-10 order and number | Kills (today's roster order: kills, deaths, assists, name) | The TAB board's score (Kill 100, Assist 50, Capture 300, Death −25) and its order |
| D7 | Marking you | Yellow rank label + a yellow ▼ over your card (the video) | Yellow kill count (today's rule) |
| D8 | Leading! | Retired: the leading Points splat grows and breathes | Keep the Leading! splat beside the leading Points splat |
| D9 | Streak wording | "<NAME> IS ON A <N> SPLAT STREAK": your Figma sentence with point 4's "splat" | As drawn: "… KILL STREAK" · add tier words (INK SPREE! … INKPOCALYPSE!) over the plate |
| D10 | Your own streak | The same plate as everyone's (the tag counter celebrates yours, K3); your KillBanner skips its "Splat Streak xN" line | A gold streak medal beside your line (not in the drawing) |
| D11 | Where streaks come from | A server `Streak` record attribute (set where kills are credited, reset per match), so players who join mid-round see the right streaks | Client only (MatchHud's KillFeats already counts everyone's streak; no server change, but a late joiner starts from 0) |
| D12 | "<Name> took 1st!" | Yes, at most one every 6 s, not in the first 20 s | No |
| D13 | Ability banners | "<Ability> ready!" when the special or the grenade unlocks (spawn locks included) | Also "<Ability> activated!" on use (the video's wording) · special only |
| D14 | Banner row | Its own row 20 px under today's SpecialPrompt pill, replacing the pill | In the event line's queue |
| D15 | Coin feed spot | As drawn, raised 60 px so the faded lines clear the ability art | Exactly as drawn (its lowest lines sit on the ability icons) |
| D16 | Coin wording | "Splatted <Name>!", "Headshot!", "Dominating!", "Assist!" | "Tagged <Name>!" as drawn |
| D17 | Coin amounts | Today's payouts (Splat 5, Headshot +3, Dominating +5, Assist 3) | Add coin bonuses for Double Splat, Revenge, Shutdown, First Splat and each 5-streak (an economy change) |
| D18 | The pill's number | Your balance + this round's coins as you earn them (paid at match end, as today) | The real balance only (it would move only on quests mid-match) |
| D19 | When the pill shows | Only when coins are earned; leaves 3.5 s after its count ends | Always |
| D20 | Coins fly to the pill | Yes | No |
| D21 | Clock format | "01:51" as drawn | "1:51" (today's TimerModel) |
| D22 | Overtime | OVERTIME in the mode spot, the clock counting up from +0:00 (today it most likely stays at +0:00) | "+0:00" as today |
| D23 | Countdown ring (last 10 s) | Moves off the top 10 into the announcement spot (×0.8); event lines wait, flag events cut in and the ring waits for their plate | Stays where it is, over the middle cards |
| D24 | Mode icon | The frame's target icon for every mode (no mode has icon art) | One icon per mode (new art) |
| D25 | Ink colours | From the match palette at runtime (InkTint pictures) | Fixed lime / pink |
| D26 | Goo | On, with `GooFx = false` for the flat look (your 10-16 pick one switch away) | Flat only |
| D27 | Event line look | Decided (you, 10-21): the Figma Announcement group `1213:823` as drawn and at its size (the orange goo plate + one line in capitals), in the ability banner's motion | — |
| D30 | Coloured words | Decided (you, 10-21): names in their team's ink, team words in that team's ink ("YOUR FLAG" in yours), streak numbers and 1ST in yellow, ability names in their rarity (§7 Colours) | — |
| D28 | Points splat sides | Your team on the left in your ink (the live rule) | Lime always on the left |
| D29 | Phones | The top 5 + you; the coin feed's main line only; the rest at today's touch spots: abilities (0.5, 0.79), guns (0.5, 0.925), kill feed top right, no key hints or gun name; the currency pill above the touch buttons (see Final look, `page/art/phone_still.jpg`) | Same as PC, scaled |

**D31-D42 (10-27, the XP Feed and NewCrossHair):** in §16, recommended and not chosen yet.

## 14. Build outline (only after you approve)

- **B0:** re-check `code_map/MAP.md` in Studio (it was written with Studio closed).
- **B1 Import:** the new Figma parts into `StarterGui.UI.Drafts` with the figma-roblox-ui-import skill: Timer, the two
  Points splats (page overlays), Leaderboard (one card of each size + the trophy), Tag Counter, Points Feed (goo plate,
  droplets, coin), the Announcement plate (page overlay `1213:823`), Currency, a Kill strip, the M MAP plate.
  - Pictures: InkTint versions (grey + white gloss) of the Points splats and the card splat; the goo plate, the droplets,
    the coin, the trophy and the target icon as they are. The Announcement plate is a 9-slice picture of the goo plate, so
    a long line stretches its middle and keeps its splashy ends.
  - The five slanted panels with 10 px corners (Clock, Tag Counter, Currency, the kill strip, the M MAP plate) become
    **9-slice pictures**, white and tinted natively (ImageColor3 / ImageTransparency), because UICorner only rounds
    rectangles. The slanted, rounded ends sit in the fixed slices and the middle stretches, so a kill strip still grows
    with its names. Their glosses are the same shapes at 10 %.
  - Text stays native.
- **B2 Template:** a copy of the live template with `Design = "Final"`, `Version = "FinalV1"`.
  - The Trythis top bar (TimerPill, score pills, meter, 20 cards, Leading badges) is replaced by `Timer`,
    `PointsL` / `PointsR`, `Top10` (10 cards) and `TagCounter`.
  - New `Announce` (lane A + lane B), `CoinFeed` (new) and `Currency`; the Minimap moves top left and the KillFeed bottom
    left.
  - GunSlots, Abilities, KeyBar, Player (HP), Crosshair and the call-outs are kept.
- **B3 Binder:** a new child `GameplayHUDNew.Final` (like `Trythis`). It runs C, S, R, K, N, M, B and the M MAP plate.
  - MatchHud hooks: `OnReward` (coins), the CTF Notify banners (flag lines), streak edges (D11) and lock ends (ability
    banners, replacing the SpecialPrompt pill).
  - The Countdown moves (D23).
  - The new goo kit `HudGoo`.
- **B4 Server (small):**
  - the `Streak` record attribute (MatchMachine `HandleElimination` + `_resetStats`, Keys, Store) (D11);
  - the overtime start time for the counting clock (D22).
- **B5 Kill feed:** StripFeed anchor options (left / bottom, step direction, left alignment, mirrored wipe / exit), the
  Figma strip shape and the » arrow. The font stays FredokaOne.
- **B6 Abilities:** no change to the slots (kept as live). The only work is the ready-banner hook (a lock ending, the
  live `ReadyAt`) and retiring the SpecialPrompt pill.
- **B7 Currency:** `store.Profile.Currency` + this round's coins; the pill and the flying coins.
- **B8 Checks:**
  - specs (GameplayHUDNew Final cases, StripFeed anchors, HudCues caps, TouchLayout zones);
  - an Edit preview, then playtests on TDM and CTF;
  - `swap.lua` / `rollback.lua` back to TrythisCardsV1, plus per-part switches (`GooFx`, the feed anchor);
  - `CHANGES.md`.
- **Parallel sessions (if you want them):** lead (template + binder top), announcements + coins + currency, kill feed
  anchoring, abilities motion + the server streak.

## 15. Files

- `figma/`:
  - `figma_group.png` (the group as rendered) and `figma_full.png` (with the page-level Points splats);
  - `announcement_1213-823.png` (the Announcement plate as drawn, 10-21);
  - `points_*.png`;
  - `dl/` (the exports the preview uses: text-free Points splats, goo plate, cards, layer SVGs, the background).
- `video_ref/`: `reference.mov` (your recording), `overview_0-17s.jpg`, `sheets/` (frame sheets of each moment used),
  `reference_screenshot_2026-10-21.webp` (the sizes, §2b), `figma_announcement_2026-10-21.webp` (your Announcement screenshot).
- `code_map/MAP.md`: the live code behind every part (read with Studio closed).
- `preview/`:
  - `record.html`, `stage.css`;
  - `src/final.js` (this plan's motion at the frame's values), `src/weapons.js` (the live gun cards), `src/kit.js`
    (curves), `src/xhair.js` (the live crosshair rig);
  - `art/` (Figma exports; the ability cards are cropped from a live capture, and the grenade card is drawn natively).
- `tools/`: `record.mjs` (headless Chrome, port **9961**; `eval` prints debug values), `render_videos.sh`, `mp4`
  (AVFoundation encoder). Re-render with `tools/render_videos.sh [demo…]`.
- `videos/final_*.mp4` + `poster_*.jpg`; `shots/` holds check frames.
- 10-27 edit: `polish/` (`figma/new_polished_gameplay.png` = the new frame as rendered, `figma/user_screenshot_2026-10-27.webp`
  = your screenshot, backups of the 10-21 preview), `tools/render_polish.sh` (renders the three `videos/polish_*.mp4` +
  `poster_polish_*.jpg`), `shots/polish/` (check frames, `compare_zoom.jpg`). The preview's new demos are `crosshair`,
  `xpfeed`, `polish` (full look) and `polishfigma` (a still at rest); `G.polish` switches the XP Feed and NewCrossHair on.

## 16. 10-27 edit: XP Feed and NewCrossHair (Figma `NewPolishedGameplay` 1309:12)

> "Edit the Gameplay UI plan a little bit. Within Figma under Splatoon UI, under the page InkShot and the frame labeled as
> "NewPolishedGameplay" replace the killfeed with "XP Feed" & the current cross hair with "NewCrossHair". Show me what
> it'll look like within the plan as a video after you animate it, tween it, and add effects"

**Status:** **BUILT + LIVE in WIP (10-27, swapped 23:04)**. You: "Studio is open, go with the recommendations and make
it live 1. make sure to import it from figma first into studio 2. Make sure its scaled for all devices Mobile, Console,
and PC". Every ★ pick D31-D42 is built:
- imported from Figma first (`StarterGui.UI.Drafts.NewPolishedHUDScreen_Import`, 0.00 px at 11 screen sizes);
- the live `UI.GameplayHUDScreen` is the FinalV2 template (XP Feed + NewCrossHair), and the 10-21 FinalV1 one is parked
  in Drafts (rollback: `build/polish/rollback.lua`);
- device checks at 11 sizes: nothing overlaps at rest. Two findings were fixed before the swap: the newest XP line sits
  8 px higher so an ability's ready stamp clears it, and on touch the feed rises with the ability row on every screen
  shape.

Record: `build/polish/CHANGES.md`. Live playtest (Team Deathmatch, 10-27) passed: the crosshair's land, bloom, hits,
splat diamond, aim, switch and Ink Form tilt (the ink arc turns with it); the XP lines, stack, count-up and coins; the
touch and gamepad layouts. Device screenshots for phone, tablet, console, PC and ultrawide are in
`build/polish/devicecheck/captures/`. The old gameplay-HUD UI and scripts are being removed at your request
(`build/cleanup/`).

**10-27 follow-up (you):** "Make it so when a player is in Ink Form the ink ammo bar moves with the cross hair, and also
make it so that it doesn't clip with the circle in the middle". Done in the plan and the videos: the ink arc now sits where
your frame draws it (it had kept its 10-21 spot, which overlapped the new ring by 3 px), it turns with the crosshair in Ink
Form, and the splat diamond, the splat ink burst and the gun switch were reworked so nothing crosses it (H3, H5, H8, H11).

**The frame.** `NewPolishedGameplay` (group `1309:12`, 1920 × 1080, where FinalGameplayHUD used to sit) now wraps
FinalGameplayHUD `1059:1884`, the Announcement plate and both Points splats. Next to the 10-21 frame:
- the orange coin line (`Points Feed` 1189:446: "915 Tagged Eva!" and its bonus lines) is **gone**, and the **XP Feed**
  `1244:2` sits in its spot, bottom centre: "[+75 Coins] Kill" with a skull, "[+25 Coins] Headshot" with a target;
- **NewCrossHair** `1308:2` is new, centred on the screen; the old `Crosshair` frame now holds only the Ink Arc, which stays;
- the bottom-left Kill Feed (`1189:471`) is unchanged.

So "the killfeed" is read as the coin line that pops when you splat someone (you called it "the Splatted" before): the XP
Feed takes its place, and the bottom-left kill feed stays as drawn (D31).

The videos also show the game's current look for the parts this edit leaves alone: the top 10 with no dark well and your
gold glow (10-23), the map 40 px lower (10-21), and no ability-ready banner (10-22). Those aren't new changes.

### XP Feed (Figma `XP Feed` 1244:2)

As drawn: each line is an off-white icon (#F4ECEA, hard 0/2 shadow at 35 %) and "[+N Coins] Reason" in Fredoka 21.5 px,
filled white → #F1E2D8 top to bottom, with a 1 px outline at 28 % and a hard 0/1.8 shadow at 42 %. Lines sit 35.5 px apart,
each centred on x 945.6, the ability row's centre. The skull (Kill) and the target (Headshot) are the frame's own vectors.
The icon-to-word gap is 9.6 px on one drawn line and 17 px on the other; the plan uses 10 px on every line.

It is the same idea as the coin lines the HUD had before the Final build (GameplayHUDNew's `CoinFeed` Line1 / Line2:
"[+5 Coins] Kill", newest at the bottom, older lines springing up 36 px, 4 at most, 3 s life); that code is still in
GameplayHUDNew.

| # | Moment | Motion |
|---|---|---|
| XP1 | A reward | The line takes the bottom slot as soon as the older lines have stepped out of it (0.1 s; they never overlap). Its icon **stamps in** (×1.6 → 1 with a small turn, 0.18 s); the words **wipe in** left to right with a 14 px slide (0.16 s); the number **counts up from 0 in gold** (0.28 s, the reference video's count-up), then turns the drawn white with a ×1.18 punch; one glint crosses the words. |
| XP2 | Ink | A small **blot of your team's ink** splats on under the icon (×0.3 → 1.12 → 1) and throws 4 droplets, then dries away by 0.6 s. No drips. |
| XP3 | One splat's lines | Kill, then Headshot, then Dominating, **0.18 s apart**, so they stack one by one. |
| XP4 | Icons | Headshot: the target **spins in** a quarter turn and its dot pulses gold, with a sparkle. Dominating: the crown drops in 10 px and flashes gold, with a sparkle. Assist: the small skull's **+ badge pops**. Kill: the skull just stamps. |
| XP5 | Stack | **Newest at the bottom**; older lines step up a row on a quick spring (about 0.12 s; D33; as drawn, Kill sits above its Headshot). |
| XP6 | Leaving | **3 s after the newest line**, they leave oldest first, 0.08 s apart: fade, rise 10 px, shrink 6 % (0.25 s). |
| XP7 | Limit | Four lines at most; a fifth pushes the oldest out. |
| XP8 | Coins | 3-5 coins fly from the line's number to the **currency pill** (D20 kept); the pill slides in, counts up and leaves 3.5 s later, as now (§9 B1-B5). |
| XP9 | Map open · phones | Hidden while the big map is open (live rule). On phones, the newest 2 lines, raised with the touch ability row (the D29 idea; see the phone still). |

Lines and amounts (D34) are today's payouts: "[+5 Coins] Kill", "[+3 Coins] Headshot", "[+5 Coins] Dominating" (the splat
that makes a 3-streak) and "[+3 Coins] Assist". The drawing's 75 / 25 read as sample numbers; raising them is an economy
change. Dominating and Assist have no drawn icon yet: the preview uses a crown and a small skull with a + badge (D35).

### NewCrossHair (Figma `NewCrossHair` 1308:2)

As drawn, centred on the screen:
- a 58.4 px **ring** (2 px, white at 48 %, a soft white glow r3 + a faint dark edge r2.5);
- an 8.4 px white **dot** (glow r4 + dark edge r2);
- four 5 px round-capped **spread lines** (17.7 px diagonals) at ±177 / ±56 px: the four sides of a diamond, spread wide.

The ink arc stays beside it, as drawn.

| # | Moment | Motion |
|---|---|---|
| H1 | Lands (match start, respawn) | The ring **draws itself** clockwise from 12 o'clock (0.3 s), the dot pops (0 → 1.3 → 1), the four lines **fly in** from ×1.6 out, 0.04 s apart. |
| H2 | Firing | Every shot **kicks the lines out** along their diagonals and flicks the dot (×1.25); the ring breathes ×1.03. The spread opens at 30/s and closes at 14/s (today's rig), so the lines settle back when you stop. The aim point never moves. |
| H3 | Each gun | The drawing is the rifle's rest. The pistol sits tighter (×0.85), the SMG at ×1.1, the shotgun at ×1.3 with a hard kick per blast. A switch shrinks the lines away where they are (0.08 s) and grows them back at the new gun's rest (0.22 s, today's switch timing), so they never cross the ink arc. |
| H4 | A hit | The lines **snap in** 14 % and back (0.16 s) and the ring flashes full white. A **headshot** flashes everything **gold**, pops the dot ×1.7 and sparkles. |
| H5 | Your splat | The lines **close into a diamond** that frames the ring and the ink arc (52 px out, 0.09 s), flash **red**, hold 0.13 s and spring back out with an overshoot. The ring pops ×1.3 (still 8 px clear of the arc); a **ring of your ink** bursts from just outside the diamond and 2 droplets fly off each line. |
| H6 | An enemy under your aim | Everything tints **red** and the ring goes to 75 % (today's hover rule); a hit still flashes white. |
| H7 | Aiming (right mouse) | The lines **glide in to half** the spread and the ring tightens ×0.85 (0.15 s); firing kicks half as much. |
| H8 | Ink Form (squid) | Dims to 30 %; the lines **burst out** and hold a little wider; it **tilts 20°** toward the way you swim (today's rule: snaps in fast, settles back). **The ink arc turns with it** round the screen centre and stays at full strength, since swimming refills it (you, 10-27). |
| H9 | Sniper charge · RPG re-arm (not in the videos) | Sniper: the lines close in toward the diamond as the charge builds and the **ring fills** clockwise; full charge flashes white. RPG: the ring empties and **refills clockwise** while it re-arms, then pops. |
| H10 | Hidden | Map open, splatted, inspect, Super Jump: hidden as today; a respawn plays H1. |
| H11 | The ink arc (you, 10-27) | Sits where NewPolishedGameplay draws it, 17 px clear of the ring (its old spot overlapped the new ring by 3 px). Nothing touches it: the ring's splat pop leaves 8 px, aiming lines 25 px, the splat diamond 7.8 px, and a gun switch no longer pulls the lines through it. |

### Videos (10-27)

| File | Length | Shows |
|---|---|---|
| `videos/polish_final.mp4` | 26 s | **the finished look**: every recommended pick on today's live HUD, a full round at full size, no captions (replaces the 20 s `polish_look.mp4`, which had a teammate splatting a teammate in its kill feed) |
| `page/art/phone_still_polish.jpg` | still | the same on a 19.5:9 phone (D29): two XP lines above the touch ability row, NewCrossHair centred |
| `videos/polish_crosshair.mp4` | 17.5 s | NewCrossHair at 2× (H1-H8, the shotgun for H3) |
| `videos/polish_xp_feed.mp4` | 13.5 s | the XP Feed at 1.45× (XP1-XP8) |

`page/art/polish_compare.jpg` puts the Figma parts next to the preview at rest, zoomed; `page/art/figma_polished.jpg` is the
frame as rendered.

### The finished look (10-27)

You asked: "Show me what it'll look like after the recommended plans are finished". `videos/polish_final.mp4` is a 26 s
round at full size with no captions: today's live HUD (as fixed through 10-23) with the XP Feed and NewCrossHair and every
recommended pick D31-D42.
- **Match start:** everything lands and the crosshair draws itself.
- **Your splats:**
  - a headshot splat, and a splat with an enemy under your aim;
  - an assist;
  - an aimed headshot that makes **Dominating**;
  - a shotgun splat.
  Each one brings the diamond, the XP lines and coins flying to the pill.
- **Ink Form:** the arc turns with the crosshair and refills.
- **Then:** their comeback, and the last 10 s with the red clock and the countdown ring.

`page/art/phone_still_polish.jpg` shows the same on a phone.

### Decisions (10-27): ★ = recommended; all chosen and built (you, 10-27: "go with the recommendations and make it live")

| # | Question | ★ Recommended | Other choice |
|---|---|---|---|
| D31 | What the XP Feed replaces | The coin line (the orange "Splatted" line, which the frame drops); the bottom-left kill feed stays as drawn | Also replace the bottom-left kill feed (no kill feed) |
| D32 | Where it sits | Raised 60 px so its newest line clears the ability icons (the coin line's D15 rule) | As drawn (its lower line sits on the ability icons) |
| D33 | Order | Newest at the bottom, older lines step up (as drawn) | Newest on top |
| D34 | Words and numbers | Today's payouts: +5 Kill, +3 Headshot, +5 Dominating, +3 Assist | The drawing's 75 / 25 (an economy change) |
| D35 | Icons for Dominating and Assist (not drawn) | A crown, and a small skull with a + badge, in the same off-white style (redraw them in Figma if you like) | Reuse the skull for both |
| D36 | Count-up colour | Gold while counting, then the drawn white | White throughout |
| D37 | Ink under the icon | A small blot of your ink + 4 droplets, no drips | None (flat) |
| D38 | Which guns get NewCrossHair | Every gun: each class shows in the lines' rest and kick, and the sniper charge and RPG re-arm in the ring (H3, H9) | Rifle, pistol and SMG only; the sniper, shotgun and RPG keep today's per-class rigs |
| D39 | Hit feedback | The lines move (snap in on a hit, a diamond on a splat) and flash white / gold / red | Colour flashes only |
| D40 | Aiming | Lines in to half, ring ×0.85 | No change when aiming |
| D41 | Squid | Today's squid rule on the new parts (dim, burst out, 20° tilt); the ink arc turns with it (decided, you 10-27) | Hide the crosshair while swimming |
| D42 | Rollback | Switches: `CrosshairStyle` = "New" ("Rig" = today's per-class rig, "Classic" the old one); the coin feed's `Style` = "XP" ("Goo" = today's orange line) | — |

### Build outline additions (built 10-27: `build/polish/CHANGES.md`)

- **B9 XP Feed:**
  - import the XP Feed parts (the two icons as pictures, plus the crown and the assist badge);
  - the words stay native: a UIGradient, a UIStroke, and a shadow copy laid out exactly like the words (the 10-21 shadow
    rule);
  - a `Final.XPFeed` binder on MatchHud's `OnReward(lines, now)` (Kind → icon + word), built from GameplayHUDNew's old
    CoinFeed line logic;
  - Final.Coins keeps the pill and the flying coins; a `Style` switch on the coin feed.
- **B10 NewCrossHair:**
  - a "New" style in CrosshairRig, so it keeps today's Sim (spread, kicks, hit and kill ticks, hostile, squid tilt,
    map / inspect gates);
  - it gains aiming (`Weapon:IsZoomed()`), the splat diamond and the ring fill;
  - parts: the ring = a round frame with a UIStroke, the dot = a round frame, the lines = rotated rounded frames, the glows
    as soft pictures; the ink arc is unchanged;
  - `CrosshairStyle = "New"`.
- **Checks:** specs (CrosshairRig New-style cases; XP Feed lines, limit and leaving), an Edit preview, a TDM playtest.
