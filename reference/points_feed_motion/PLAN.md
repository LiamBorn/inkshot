# Points feed motion: plan (WIP place, 2026-10-11)

Status: **plan + preview only. Nothing in the place has changed.** The build waits for your go and your answers to
the decisions in §6.

Your request:
> Create me a Plan to animate/tween the "+5p" list frame (See Image, of what im talking about)
> 1. After the plan is made allow me to see what it'll look like before implementing
> 2. Do a UX check to make sure this pop up doesn't take up the too much of a players screen
>
> Then see if anything else can be changed

How I read it:
- **The "+5p" list frame** is the points feed, `StarterGui.UI.CombatTextScreen.Screen.PointsFeed`: "+8p Eliminated
  CoolChamp531" on the orange splash, with "+3p Headshot" / "+5p Dominating!" rows under it.
- **Animate/tween it:** give the whole thing proper motion: in, a second splat while it is up, the hold, and out.
- **See it first:** an interactive preview that plays today's feed and the planned one over real frames of the game.
- **UX check:** measure how much of the screen it takes, where, and for how long, on PC and on phones.
- **Anything else:** other changes worth making to the feed (§5).

**The preview:** https://claude.ai/artifact/97MKwmaqTHfXTSNCN43ZjC (private). Local copy: `preview/index.html`;
rebuild it with `python3 preview/build.py` after editing `preview/template.html`. It replays today's feed step for
step from the live code and the planned motion, over two live captures from 2026-10-11, with a UX overlay.

Sources:
- Live code, read in Studio today: `MatchHud.Screens.CombatTextScreen` checksum **3040823975**, the same as
  `reference/points_feed_tween/code/CombatTextScreen.lua` (2026-10-08). `HudScreens.spec` has the feed's four tests.
- The template, measured in Studio (Edit, 1919 × 1080 viewport) together with the HUD around it.
- The house motion language: `reference/ui_motion/PLAN.md` and the `Client.UI.InkSplat` kit.
- Your screenshot, and today's live captures (`muzzle_barrel_check`, `settings_live`) for the preview's backdrop.

---

## 1. In short

- **One motion pass in the ink-splat language.**
  - **In:** the number stamps, the splash shoots out to the right from behind it and lands with one small squash,
    a few droplets fly off its tip, the name decodes as it does today, and the bonus rows slide in one by one.
  - **Out:** the rows slide away one at a time, then the splash dries (shrinks and fades). Today everything fades
    at once.
- **A second splat no longer blanks the feed.** The line punches, the new name decodes, the number keeps counting
  up (a running total), the old rows slide out and the new ones slide in. Today it disappears and starts over.
- **Smaller and off the crosshair line (UX).**
  - Today it covers **75 %** of the crosshair line to the right of the crosshair and **4.4 %** of the screen, for
    3.75 s after every splat.
  - Planned: **0.72×** the size, its top 56 px **below** the crosshair line on PC and controller, **2.3 %** of the
    screen, gone 2.7 s after the last splat, and the splash dims to 60 % after 0.9 s.
  - Phones keep today's spot, which is the only free pocket there, at the smaller size. That also stops the bottom
    row from touching the ZOOM and grenade buttons.
- **The decode stays.** It came from your reference video, and it reads well.

---

## 2. What it does today

From the live `CombatTextScreen` (stepped by `MatchHud`; `OnKill` comes from `CombatantEliminated`, `OnAssist` from
an assist in the same event):

| Time after the splat | What happens |
|---|---|
| 0 | The kill line fades in (0.04 s). The splash grows out from its left edge over 0.2 s. |
| 0 | The number flashes yellow (0.18 s) and bounces from ×1.35 (Back ease, 0.25 s). |
| 0–0.2 s | The name decodes left to right: white letters, three dark flickering ones ahead. |
| 0.04–0.64 s | The number counts up from the splat's coins to the total, then bounces (×1.25). |
| 0.10 / 0.145 s | Bonus rows fade in (0.05 s) and decode (0.12 s); their numbers bounce (×1.3). |
| 0.64–3.4 s | It holds at full strength. |
| 3.4–3.75 s | Everything fades out together (0.35 s). |
| a new splat | Everything blanks and starts over. |

**Problems found:**
1. **The splash is squeezed, not revealed.** The code animates the picture's width, so the art is squashed
   sideways while it grows (it starts at 8 % of its width). It reads as a stretch, not as ink.
2. **Hard restart.** A second splat inside 3.75 s wipes the line and replays the entrance. In a fight that means a
   flicker per splat, and the first name and its coins vanish mid-read.
3. **Flat exit.** All rows fade at once; nothing tells the eye it is leaving.
4. **It sits on the aim line** (§4): the splash runs across the crosshair's height, right where targets are.
5. **Long names shrink the whole line.** A name past `MaxRight` makes the line's text smaller, not shorter.
6. **The count-up's closing bounce never plays.** `stepFeed` only fires it when the number changes at `u >= 1`, but
   the rounded number reaches its total earlier (for +3 coins, at u ≈ 0.59), so that branch is dead.

---

## 3. The new motion

All times are seconds at 1× (real time; D1). One constant, `CombatTextScreen.FeedTimeScale = 1`, scales them all,
so ¼× is one number if you want it.

### 3.1 First splat (the feed was hidden)

| Time | Part | Motion | Curve |
|---|---|---|---|
| 0.00–0.18 | Number "+5p" | **Stamps** down: ×1.6 → ×0.96 at 0.08 → ×1. Yellow flash as today. | InkSplat Stamp preset |
| 0.00–0.14 | Splash | **Shoots out** to the right from behind the number: a clip that uncovers the art, so it is never squeezed. | quartic ease-out |
| 0.00–0.24 | Splash | **Lands**: height ×0.55 → ×1.08 at 0.09 → ×1. Width overshoots ×1.04 at the end of the shot, then ×1. | Splat-style, one overshoot |
| 0.02–0.22 | Name | **Decodes** left to right, as today. | unchanged |
| 0.10 | Droplets | 4 fly off the splash's tip and 2 off its tail, stop on a short drag, sit, dry by about 0.8 s. | InkSplat drops |
| 0.10 / 0.145 | Bonus rows | **Slide in** from 13 px left (0.16 s) and fade in (0.06 s) while they decode (0.12 s). Their numbers stamp (from ×1.45). | cubic ease-out |
| 0.04–0.64 | Number | Counts up to the total, then **punches** (×1.12, 0.22 s). | as today, punch from the kit |
| ~0.86 | | Everything has settled (the count's punch and the droplets end). After this only the splash's dim changes. | |
| 0.90–1.20 | Splash | **Dims to 60 %.** The text stays at full strength. | cubic ease-out |

### 3.2 Another splat or an assist while it shows (combo)

| Time | Part | Motion |
|---|---|---|
| 0.00–0.22 | Kill line | **Punches** ×1.1 around its left end (the number side). |
| 0.00–0.14 | Splash | Back to full strength; re-shoots from 70 % of its width; 3 droplets. |
| 0.00–0.20 | Name | The new victim's name decodes. |
| 0.00–0.45 | Number | Flashes yellow and **keeps counting** from what it shows to the running total, then punches. |
| 0.00–0.12 | Old rows | Slide 14 px right and fade, bottom row first (0.03 s apart). |
| 0.10 / 0.145 | New rows | Slide in like §3.1. |

Rules:
- **A splat** replaces the name and the rows; the number is everything earned since the feed appeared.
- **An assist** keeps the name. "+3p Assisting" slides in at the top of the rows, the rows under it move down a slot
  (0.18 s), a row pushed past the second slot slides out, and the total counts up by 3.
- **The hold restarts** at every event. The running total resets once the feed has left.
- The same splat reported twice within 0.6 s still counts once.
- With the feed hidden, an assist shows "+3p Assisting" on the kill line, as today.

### 3.3 Leaving (2.4 s after the latest event; D5)

| Time | Part | Motion |
|---|---|---|
| 2.40 | Rows | Slide 16 px right and fade, **bottom row first**, 0.04 s apart (0.14 s each). |
| +0.08 | Kill line | The text fades (0.08 s), then the splash **dries**: shrinks to ×0.85 toward its left end and fades (0.16 s). |
| ~2.70 | | Hidden. |

### 3.4 Reduced motion, graphics, devices

- **Reduced motion** (Roblox setting): no slides, stamps, punches, squash or droplets. Content appears at once, a
  combo swaps at once with the number set, and the exit is a 0.12 s fade. The dim stays (it is a fade, not motion).
- **Graphics:** droplets 6 on High, 4 on Medium, 0 on Low (`InkSplat.dropletCount`).
- **Touch:** the same motion, at the touch position (§4.3).

---

## 4. UX check

Rects were measured in Studio from the live templates at 1080p; phones use the same scale layout and
`TouchConfig`'s stated 0.513 px per unit at 844 × 390. The script is `ux/geometry.py` and its output is
`ux/geometry.json`.

The targets are my working rules of thumb for a combat pop-up (common shooter HUD practice), not a formal standard.

### 4.1 PC and controller (1920 × 1080)

| Check | Target | Today | Planned |
|---|---|---|---|
| Screen taken (its box) | ≤ 3 % | **4.4 %** (5.2 % with a long name) | 2.3 % (2.7 %) |
| Crosshair line (y 500–580, crosshair to x 1440) | none of it | **75 % covered** | 0 % |
| Centre of the screen (middle 40 % × 40 %) | ≤ 10 % | **13.7 %** | 9.1 % |
| Kill line text height | close to the HUD's other labels | **38 px** | 27 px |
| Solid splash ink | as little as possible | 20,100 px², at full strength throughout | 10,400 px², 60 % after 0.9 s |
| On screen after a splat | ≤ 3 s | **3.75 s** | 2.7 s after the last event |
| Repeated splats | no flicker | **blanks and restarts** | continues |
| Gap to other HUD parts | ≥ 24 px | **6 px** (gun list), 12 px (kill feed), 18 px (incoming-shot arrow) | ≥ 39 px |

**Verdict: today's feed takes too much of the screen in the worst place.** It is not that big overall (4.4 %), but
its splash runs straight across the crosshair's height, 119 px to the right, where an enemy stands when you track
them. The preview shows it on today's capture: the enemy right of the crosshair disappears behind it.

### 4.2 Where it goes (D4)

- **Today:** top-left (1079, 490), 478 × 189 px. The kill line spans y 490–580, across the crosshair line (y 540).
- **Planned, PC and controller:** top-left **(1100, 596)**, 344 × 136 px at 0.72×.
  - It sits 140 px right of the crosshair and its top is 56 px below the crosshair line.
  - It is clear of the incoming-shot arrow (39 px), the crosshair box (41 px), the gun list (50 px), RELOADING and the
    ammo gauge.
  - A long name stops at x 1513 (`MaxRight` 1.2 feed widths).
  - In today's first-person captures the gun model sits below it.

### 4.3 Phones and tablets

| Screen | Today | Planned |
|---|---|---|
| Phone 844 × 390 | 3.6 % of the screen, **17.5 % of its height**; at full reach the bottom rows **touch ZOOM and the grenade button** (up to 11 px) | 1.9 %, 12.6 % of the height, 9 px clear of the grenade button |
| Phone 667 × 375 | 4.4 %, 17.5 % of the height | 2.3 %, 12.6 % |
| Tablet 1024 × 768 | 3.3 %, 13.1 % of the height | 1.7 %, 9.5 % |

- **Touch keeps today's spot** (top-left 1079, 490 in design pixels) at the new size. On a phone, the PC position
  would land on the grenade button (30 px into it). Right of the crosshair is the only free pocket above the
  thumb buttons.
- The template gets a `TouchPosition` attribute, and the screen uses it while the HUD is in touch layout.
- The touch numbers come from the config's stated unit. The build re-checks them in Studio with `TouchLayout` at
  844 × 390, 667 × 375 and 1024 × 768.

---

## 5. Other changes worth making

| # | Change | Why | My take |
|---|---|---|---|
| E1 | **Splash in the enemy's ink** (the victim's team colour) | In your screenshot the orange splash sits on orange turf, your own ink, so the splash disappears and only the outlines carry the text. Enemy ink always contrasts with your turf, and it says whose ink you just splatted. Needs a white copy of the splash art plus a separate shine layer (as done for the damage arrow), one upload. | **Recommended** |
| E2 | **Dim to 35 % while zoomed** (right mouse / ZOOM) | Zoomed is when the centre matters most. One flag from WeaponController (`IsZoomed`) through MatchHud. | **Recommended** |
| E3 | **Long names end in "…"** after 16 letters | Today a long name shrinks the whole line's text. A cut keeps the size steady. | **Recommended** |
| E4 | Settings: "Points pop-up: Full / Compact / Off" | Some players want a clean screen. Compact = number only. The Settings panel is live; this would be one more row. | Optional |
| E5 | Colour the bonus words: Headshot gold, Dominating! pink | Faster to tell bonuses apart at a glance. | Optional |
| E6 | A sound | Coins already chime when you pick them up (`CoinPickup`), so a feed sound would double it. | Not recommended |

---

## 6. Decisions (my recommendation in bold)

| # | Question | Options |
|---|---|---|
| D1 | Speed | **1× (real time): a combat pop-up has to read in a blink** / ¼× like the death screen, respawn and HUD splats (the kit's `TimeScale` 4) |
| D2 | A second splat while it shows | **combo: one line, running total, the newest name, rows swap** / restart like today / a new line per splat (the frame grows) |
| D3 | Size | **0.72× (kill line 27 px)** / 0.85× (32 px) / keep 1× (38 px) |
| D4 | PC & controller position | **below the crosshair line, 140 px right (1100, 596)** / today's spot, just smaller / bottom centre over the abilities |
| D5 | How long it stays | **2.4 s after the latest event** / 3.4 s like today / 2.0 s |
| D6 | Splash during the hold | **dims to 60 % after 0.9 s** / stays at full strength |
| D7 | Droplets | **on (6 High, 4 Medium, 0 Low)** / off |
| D8 | Extras from §5 | **E1, E2, E3** / pick any |
| D9 | Rollback | **a `Motion = "Classic"` attribute on PointsFeed brings today's motion back until you're happy** / no switch |

---

## 7. Build steps (after your go)

| Step | What | Done when |
|---|---|---|
| S0 | Re-pull `CombatTextScreen`, `MatchHud`, `HudScreens.spec` and the template; check checksums; tell the peer sessions which files I'm editing. | sources match, or the plan is rebased |
| S1 | **Template:** `PointsFeed` Size ×0.72 and the new Position; `TouchPosition` = today's spot; `PrevPosition` / `PrevSize`; its strokes' `BaseThickness` 3.8 → 2.7 so outlines stay in proportion; a `Note`. | Studio rects match §4 |
| S2 | **`CombatTextScreen`:** the feed as phases (In, Combo, Hold, Dim, Out); row slots; the splash clip (a `UIGradient` "Wipe" on `KillRow.Art`, no more width squeeze); squash through Size; stamp / punch / dry from `InkSplat` at `FeedTimeScale`; droplets with `InkSplat.Spray` on a layer under the feed; running total; touch position; `Inspect()` adds `FeedPhase`, `FeedRunning`, `FeedRows` and `FeedDim`. Classic path kept for D9. | the specs below pass |
| S3 | **`MatchHud`:** pass the touch layout in CombatText's `Step` frame (E2: the zoom flag too). | |
| S4 | **`Tests/Hud/HudScreens.spec`:** update the four feed tests; add combo, assist-in-combo, dim, exit order, touch position, crosshair-line clearance, reduced motion. | Hud group passes |
| S5 | **Check:** an Edit-mode preview with a stepped clock (frames at 0.05, 0.12, 0.3, 1.5, 2.55 s and a combo), the full suite with Studio drawing, then a bot round: deploy, the hunt loop, a frame log of the feed. Touch layout via `Device "Touch"`. | captures + logs match the plan; **your OK** |
| S6 | `CHANGES.md` with checksums, the before / after copies and the rollback. | |

E1 (enemy-ink splash) adds an art step to S1: a white splash with a separate shine layer, uploaded, tinted with the
victim's ink at runtime.

---

## 8. Risks and gotchas

- **Shared scripts.** Other sessions edit `MatchHud` and `HudScreens.spec`; re-pull and rebase right before each
  push, and check checksums.
- **Screen fades put transparencies back.** If the HUD fades while the feed is dimmed, a fade can restore the
  splash's recorded transparency. The dim is re-applied every frame, so it corrects itself.
- **Two UIScales on one part don't work.** The number keeps its existing `HudPop` scale; the kit's curves drive that
  one.
- **Timed specs need Studio drawing** (the NumberValue probe), as for every motion spec.
- **InkSync / Rojo could overwrite Studio-only edits.** Copies and a re-apply script go in `code/`.
- **Captures lag 5–8 s in Play mode,** so the motion is judged from Edit-mode frames at fixed times plus a frame log.
- **Playtests write XP to the Studio test profile.** I'll tell you after any match playtest.
