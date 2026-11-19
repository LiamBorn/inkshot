# INKWAVE UI motion: the ink splat redesign (plan)

Status: written 2026-10-09 for the WIP place (116196356143708). **Partly built the same day** (see `CHANGES.md`):
- the death screen (§4.1), with drips whose drops really fall;
- the respawn wipe, for the respawn only (§4.2);
- the HUD's score, kill-card and kill-banner reactions (§4.5). The +Np pop-up and the last-seconds countdown were
  left as they are.

Everything plays at **1/4 speed** (your call): `InkSplat.TimeScale = 4`, so every time in this plan is ×4 in the game.
The rest of the plan waits for your go.

Your request:
> Create a new tween animation plan for UI. I'd like to redesign the entire animation/tween effects for the UI
> within the game. For any ink gooey splats that are within the game please change the animation effect to of a
> ink splat. After you create me a plan show me how you plan to having ink splats to look like for the UI frames

How I read it:
- Every UI animation in the game gets one shared look and one set of timings.
- Every **gooey** motion becomes an **ink splat**. Gooey here means stretching, oozing, jelly wobbles, breathing
  blobs and the goo hole. In an ink splat, ink hits the screen, spreads with one small overshoot, throws droplets,
  and then sits still.
- Only the screen UI is in scope. The 3D effects (shots, squid, Super Jump, and the planned death goo burst) are
  not part of it. D12 asks about the death burst.

**The preview** shows how the splats look on your UI frames. It is built from your game's own art:
https://claude.ai/artifact/DEYGoA5AAGc6huqAHM9ZSU (local copy: `preview/index.html`; rebuild it with
`python3 preview/build.py` after editing `preview/template.html`).

Sources:
- **Scripts:** a read-only survey of the newest local copy of every UI script. The base is the 2026-10-08 mirror
  (`weapon_showroom/code/mirror`). The later changes are laid over it from each feature's `code/` folder: kill
  banner tween, points feed, kill feed slide, death screen entrance, respawn smoothing, boot races, showroom,
  health bar colours.
  Studio wasn't connected today, so **re-check every script against the live place before editing it (M0).**
- **INKWAVE:** the original source in `reference/inkwave`, in particular the splat motion in its `ui.css` and
  `hud.css` (§2.3).
- **Change notes** of every UI animation done so far: `deathscreen_goo`, `respawn_smooth`, `lobby_drips`,
  `deathscreen_entrance`, `killbanner_tween`, `points_feed_tween`, `topbar_wiggle`, `score_pop`.

---

## 1. In short

- **One motion language: the ink splat.** A UI element arrives like ink fired at the screen:
  - it hits fast (0.09 s);
  - it overshoots once (×1.12) and settles (0.14 s);
  - it throws a few droplets;
  - then it **stays still**.

  It leaves by drying: a quick shrink and fade (0.16 s). Screens change under a cover of splats, and a
  splat-shaped hole blasts it open.
- **Every gooey effect becomes a splat (§3).** That covers:
  - the death screen's goo hole, creep and wobble, and its growing drips;
  - the death card's jelly landing and its breathing;
  - the respawn goo wipe and the dripping clear of the deploy splatter;
  - the lobby plates' oozing drips and the button drips;
  - the kill banner's jelly squash and the score boxes' springy kick;
  - the enemy-ink border's breathing.
- **Everything else is retimed, not removed (§3):**
  - pops become stamps;
  - bumps become punches;
  - screen pops become splat landings.

  All of it shares the same curves and numbers. Things that already work and aren't ink stay as they are: the
  kill feed springs, count-ups, the points feed decode, the showroom's TV, and the health bar.
- **Built once as a kit**, `Client/UI/InkSplat`, with every number in one config, `UiMotionConfig` (§5). The
  screens then switch over one at a time. Until you're happy, the switch `Style = "Classic"` brings today's motion
  back (D8).
- **Art:** the five white splats already in `InkSplatterScreen` (Splat1–5) cover almost everything. One new
  picture is generated from them: the splat-shaped hole for the wipe (§7). Droplets are plain round frames, so
  they need no art.

---

## 2. The ink splat language

### 2.1 Rules

1. **Fast in, still at rest, quick out.**
   - Entrances take 0.14–0.26 s and exits take 0.16 s.
   - Nothing loops once it has landed. The store's attention loops are the exception (D5).
2. **One overshoot, never a wobble.** The scale goes past its size once and settles without dipping under it.
   - No damped springs, sine sways or squash-and-stretch cycles.
3. **Droplets carry the energy.**
   - A landing throws 6–10 droplets. They fly out, stop on a short drag, sit for about half a second, then dry.
   - After the hit, the droplets are the only things still moving.
4. **Ink comes from somewhere.**
   - Big landings start turned (up to 24°) and land straight, as if thrown.
   - Things that sit on a surface, like labels and numbers, stamp down onto it from above (×1.6 → ×1).
5. **The colour means something:**
   - your team ink on your HUD and your respawn;
   - the killer's ink on the death screen;
   - the element's own colour in the menus (D6).
6. **Readable first.** Text never turns more than 6°, and it is at rest within 0.2 s.

### 2.2 Motion tokens (`UiMotionConfig`)

Times are in seconds. Scales multiply the authored size.

**Landing presets:**

| Preset | Used for | Starts at | Peak | Peak at | At rest | Turn |
|---|---|---|---|---|---|---|
| **Splat** | ink art: splats, plates, banners, wells, side buttons | ×0.20 | ×1.12 | 0.09 | 0.23 | 24° → 0 |
| **Panel** | frames that hold content: panels, cards, pills, popups | ×0.60 | ×1.04 | 0.10 | 0.24 | 4° → 0 |
| **Stamp** | titles, names, numbers, labels | ×1.60 | ×0.96 | 0.08 | 0.18 | 6° → 0 |
| **Dot** | droplets, slots, small icons | ×0 | ×1.15 | 0.06 | 0.14 | none |
| **Wipe** | full-screen cover splats | ×0.30 | ×1.06 | 0.10 | 0.20 | 16° → 0 |

The hit uses a quartic ease-out, `1 − (1−u)⁴`. The settle uses a cubic ease-out, and the dry a quadratic
ease-in.

**Reactions:**

| Reaction | What it does | Time |
|---|---|---|
| **Punch** | Something already on screen reacts (a score, a kill card): ×1 → ×1.12 → ×1. | 0.06 + 0.16 |
| **Press** | A button goes ×0.93 → ×1.06 → ×1. A splat bursts behind it (×0.35 → ×1 in 0.08 s, then it fades over 0.32 s while spreading to ×1.12). It throws 6–8 droplets. | 0.26 |
| **Hover / gamepad select** | ×1.04, and 2–3 small droplets flick off once. Drawn drips flick once (×1.3 and back). | 0.10 (+0.23 flick) |
| **Dry** (leaving) | The contents fade in 0.06 s. Then the frame shrinks to ×0.85 and fades. | 0.16 |
| **Flash** (backing ink when a frame opens) | Two splats land behind the frame 0.05 s apart: a darker shade, then the ink. They sit, then fade. | lands 0.23, holds 0.30, fades 0.35 |
| **Stagger** | The gap between parts of one screen. A whole entrance is capped at 0.35 s. | 0.04 |

**Droplets:**
- **Count:** 10 per splat on High graphics, 6 on Medium. None on Low or with reduced motion.
- **Flight:** they launch from 0.9 of the splat's radius and fly 0.15–0.6 of the radius further. A drag of 14/s
  stops them in about 0.25 s. While fast, they stretch up to 2.4× along their path.
- **After landing:** they sit 0.35–0.55 s, then dry in 0.3 s.

**Wipe:**
- **Cover:** 5 splats land 0.045 s apart; the screen is covered at 0.30 s.
- **Reveal:** a splat-shaped hole opens from the centre. It is fast at first: a cubic ease-out over 0.45 s, up to
  1.15× the size that clears the corners. It turns 25°/s, and a white flash at its rim lasts 0.14 s. The screen
  is clear of ink after about 0.2 s.

**Reduced motion** (Roblox's setting, as today): every landing becomes a 0.12 s fade, with no scale, turn or
droplets. Wipes fade in and out.

### 2.3 Where it comes from

INKWAVE's own UI already moves this way (`reference/inkwave/styles/ui.css`, `hud.css`):
- its splats land from ×0.2 and −40° to ×1.1 at 18 % of the animation and ×1 at 30 % (`iw-bn-splat`,
  `iw-kill-splat`), on its "spring2" curve;
- its ink bursts throw droplets at even angles with a little gravity, and the droplets shrink as they land
  (`inkBurst`);
- its modals open with a splat-shaped mask that grows from a point (`splatClip`). Its stage select lands two ink
  layers before the new art (at 0, 0.05 and 0.12 s).

The tokens above keep that shape but run a little faster, because a Roblox screen has many parts that each land.

---

## 3. What the game does today, and what changes

### Gooey: replaced by splats

| Where | Today | Code |
|---|---|---|
| Death screen border | The screen is covered for 0.08 s. A goo hole pops to ⅓, grows past the frame (×1.03) and settles. The frame then creeps 5 % smaller and wobbles (±0.4 %, 1.3 Hz) until the respawn. | `SplattedScreen.gooScale`, `GOO_*` |
| Death screen drips | The 9 border drips stretch steadily until the respawn (`Grow` 149–430 design px). | `gooDripLength`, `Border.Drips` |
| Death card | The jelly splat lands with a damped wobble, `1 − e^(−6p)·cos(11p)` over 0.6 s: ×1.21 at 0.14 s, a dip to ×0.96 at 0.32 s (the code comment says ~1.18; the formula gives 1.21). The name squashes under 1, the tag swings in and the wells roll in (±150°). Then everything breathes, sways and bobs. | `cardMotion`, `ENTRANCE`, idle |
| Respawn wipe | Ink closes in onto a glowing dot (0.25 s), the dot breathes, then a soft blob hole opens (0.6 s). | `Client.UI.GooWipe` |
| Deploy splatter (lobby → match) | 5 splats cover the screen. That part is already a splat. The clear then slides them down the screen "like a drip" (0.42 s). | `InkSplatter.Timeline` |
| Lobby plates (GAMEMODES / SPAWN / PASS) | While hovered, the drips run down to ×1.5–1.66, hang, pull up and rest: a 3.9 s ooze loop. | UiFx `DripStyle "Ooze"`, `DripMath` |
| Button drips | Buttons with `Drip` children grow drips on hover. On a click the drips splash: pull up, drop, settle. | UiFx `"Run"` drips |
| Kill banner | The "green jelly" lands with Back 2.6 and a squash-and-stretch wobble, floats while held, and wobbles again on a chain. | `HudCallouts` banner |
| Score boxes, kill-bar cards | A springy kick on each point or kill (10°, 4.5 Hz, 0.9 s). | `GameplayScreen` wiggle |
| Enemy-ink border | It oozes in and breathes (`0.006·sin(4t)`) while you stand in enemy ink. | `GameplayScreen` EnemyInkBorder |
| Judge markers | The blob markers swell (×1.35) and vanish. | `JudgeScreen` |

### Not gooey: retimed to the tokens

| Where | Today | Code |
|---|---|---|
| Screen open / close | Fade 0.18 / 0.14 s. Pop ×0.94 → 1 in 0.24 / 0.16 s. Slide 6 % in 0.3 / 0.2 s. | `UiScreens.Transitions`, `ScreenPolicy` |
| HUD pops | `Ui.pop`, Back Out from ×1.25–1.5: the timer, points, toasts, labels, ability seconds, ink warning and map vote. | `MatchHud.Ui` |
| HUD bumps | `Ui.bump`, linear: ×1.1 on the score box, ×1.2 on the kill card. | `MatchHud.Ui` |
| Button feel | Hover ×1.04 over 0.16 s, press ×0.95 over 0.07 s. | UiFx |
| Lobby entrance | The side buttons slide in from the left and the plates rise from below (Back Out, 0.42 / 0.5 s). The exit slides them back. | `LobbyScreen.PlayIntro` / `PlayExit` |
| VOTE hop, "soon" wobble | A Back Out spring-up; a rotation shake. | `LobbyScreen.SetVote`, `Common.wobble` |
| Countdown, call-outs, special prompt | The number pops (Back 2.4) and the ring pulses. Call-outs slide in with Back 1.9; the pill pops with Back 2. | `HudCallouts` |
| Round end | Judge: the title pops, then the bars, the splash and the winner stamp. Results: the banner stamps in and the rows slide. | `JudgeScreen`, `ResultsScreen`, `ResultsTimeline` |
| Store | The bundle card pops (Back, 0.35 s), with a NEW! stamp and wobble loop, a chest bob and sway, and sparkles. Buy buttons sink when pressed. Success plays a ring, confetti and an "UNLOCKED!" slam. The gift picker slides in, and the gift box bounces. | `MonetizationPackScreen`, `StoreButtons`, `GiftPicker` |
| Shop purchase | No motion. The only feedback is a "Purchased!" notice. | `WeaponShopScreen`, `LobbyController` |

### Kept as they are

- the kill feed's spring slide, the coin count-ups, the points feed's decode and the stats-card bars;
- the showroom: its TV on / off (D11) and its wall splats, which already pop in like splats;
- the health and ink gauges, enemy health bars, damage arrows and low-ink pulses (these are signals, not
  decoration);
- the old menus (dormant in rotation mode) and the admin panel (a tool, not game UI).

### Found on the way (to confirm in Studio)

- **Two UIScales on one object.** Roblox uses only one of them. The kit drives one scale per part, which fixes
  both cases:
  - the ink warning label has `HudPop` and `InkPulse`;
  - the ability buttons get `Ui.pop` on a button that UiFx already scales.
- **Reduced motion is ignored** by the death border and its drips, the countdown bump, the ready pop, the judge
  screen and the banner's exit. The kit handles reduced motion for every effect.
- **No spec covers** the death card entrance, the banner and call-out curves, the HUD pops or the store tweens.
  The kit's spec tests its curves once, and the screens reuse them.

---

## 4. Screen by screen

### 4.1 Death screen (in the killer's ink)

Times are seconds after the splat.

| Time | New | Today |
|---|---|---|
| 0.00–0.07 | **The hit:** one huge splat of the killer's ink lands over the whole screen. | covered for 0.08 s |
| 0.07–0.32 | It **blows off**: it spreads to ×1.35 and fades, so the view comes back in a burst. | the goo hole pops to ⅓ and grows |
| 0.02–0.16 | **The border slams in from the edges.** Tiles and drips land as one group, so no seams show: ×1.30 → ×1 with the quartic ease-out. It has no overshoot, because an overshoot inward would open gaps at the screen's edges. | grows past the frame, settles at 0.68 s |
| 0.10 | **Droplets on the glass:** 12–16 droplets of the killer's ink fly in from the border's inner edge. They stick where they land until the respawn cover. | none |
| 0.18 | The card's **jelly splat** lands (Splat preset) and throws 8 droplets. | jelly wobble, 0.6 s |
| 0.28 | The **killer's name** stamps (×1.9 → ×1). | a slam that squashes under 1 |
| 0.36 | **SPLATTED BY** stamps at its authored −5°. | drops in, swinging |
| 0.40 | The card's **droplet** pops onto its spot (Dot preset). | flicks out |
| 0.44 / 0.50 | The **avatar well**, then the **countdown well**, land (Panel preset, turning 8° → 0). | roll in from the sides (±150°) |
| 0.56 | The first **number** stamps. | — |
| 0.66 | **Respawn** rises into place (0.25 s). | at 0.78 s, over 0.4 s |
| 0.85 | The **Super Jump hint** lands (Panel preset). | slides up at 1.0 s |
| ~1.1 | Everything is in. | 1.5 s |
| each second | The number stamps (×1.45 → ×1, 0.18 s). RESPAWN NOW's ready pop becomes a punch with a few green droplets. | bump ×1.5 (outBack) |
| until the respawn | **Nothing moves.** No creep, no wobble. The drips hang as drawn. Nothing breathes, sways or bobs. | creep + wobble; drips grow; the card idles |

- **The border art doesn't change.** It stays your DeathScreen slime border. D2 offers a border built from splats
  instead.
- **Drips:** `Border.Drips` stay in the template, because they're the drawn drips. Their `Grow` is ignored in
  Splat style.
- **The flood panels** (`FloodTop` and the others) are not used, because the border no longer starts closed.
- **Unchanged:**
  - the killer-ink tint, the headshot and RESPAWN NOW's rules;
  - the death screen fading out while the map is open;
  - the parked Group 310 layout (`floodScale`).

### 4.2 Respawn and the deploy wipe (one wipe for both)

`InkSplatter` becomes the only cover again. GooWipe retires, but its template part and code stay for Classic.

| Time | New (respawn: your ink) | Today |
|---|---|---|
| 0.00–0.30 | 5 splats of your ink land one after another (0.045 s apart, Wipe preset). They throw big droplets across the part of the screen still showing. A solid ink backdrop seals the gaps at 0.28 s. | GooWipe: ink closes onto a dot (0.25 s). InkSplatter: 5 splats, covered at 0.5 s. |
| covered | The ink sits still. Under it, the flow is unchanged: the death screen hides, the camera cuts back, the HUD shows. | the dot breathes and glows |
| reveal (0.45 s) | A splat-shaped hole blasts open from the centre, with a white flash at its rim. The screen is clear after about 0.2 s. | GooWipe: a blob hole opens over 0.6 s, speeding up. InkSplatter: the splats slide down "like a drip". |

- **Deploy from the lobby:** the same wipe. The camera cuts to your character under the cover, as today. Its
  colours follow D6.
- **Timing:** RespawnFlow's `CoverLead` becomes 0.35 s (covered at 0.30 s, plus a frame of margin). The cover is
  still complete just before the timer's respawn, as today.
- **Unchanged:** RESPAWN NOW still starts the cover at the press, and `Hold` (the least time covered) stays
  0.12 s.
- **Match end:** the match-end plan's "goo wipe between parts" (its D9) uses this wipe.

### 4.3 Lobby

| Moment | New | Today |
|---|---|---|
| The lobby appears (every show) | The side buttons land one by one (Splat preset, 0.06 s apart), each throwing 3 droplets in its own colour. The gem and coin rows follow (Panel preset). The plates land with bigger splats (0.08 s apart, 8 droplets each), SPAWN last. Each plate's title stamps 0.05 s after its plate. | Side buttons slide in from the left; plates rise from below (Back Out). |
| Deploy (exit) | Everything dries in a 0.03 s stagger (0.16 s each), then the wipe. | Slides out and drops. |
| Hover a plate | ×1.04. Its two drips flick once (×1.3 and back in 0.23 s), and 2–3 droplets flick off. | The 3.9 s ooze loop. |
| Click a plate | A press. A splat of the plate's colour bursts behind it with 8 droplets, and SPAWN's title stamps again. | The drip splash. |
| Click a "soon" button | **A dud:** the same crisp shake, plus a few grey droplets that fall off. | A rotation shake. |
| VOTE (GAMEMODES ⇄ VOTE) | The plate lands again as a splat with its new title. | A Back Out hop. |
| Coin count-up, SPAWN shine | unchanged | |

### 4.4 Menu screens and the store

**Screen open / close.** A new UiScreens transition, `"Splat"`:
- **In:** each top-level section lands in reading order (left to right, then top to bottom), 0.04 s apart. Panels
  use the Panel preset and buttons the Splat preset. The screen's main section gets a backing ink flash (D4). The
  contents fade in with their section, as the fade does today.
- **Out:** every section dries at once (0.16 s).
- **Screens:**
  - **Splat:** LoadoutScreen, LoadoutEditScreen, WeaponShopScreen, MapVotingScreen, MonetizationPackScreen.
  - **Splat without droplets or backing ink:** StageMapScreen, which you open constantly.
  - **Fade stays** for the HUD, the death screen, the lobby (it has its own entrance) and the judge.
  - **ResultsScreen** goes from Slide to its own board entrance (§4.6).
  - **GunPreviewScreen** keeps None, because the TV covers it.

**Actions:**

| Moment | New | Today |
|---|---|---|
| Equip a loadout | The card punches, and a splat of your ink bursts behind it. | The look swaps instantly. |
| BUY → CONFIRM in the shop | The button punches on CONFIRM. | Text only. |
| A purchase succeeds | A big splat in the weapon's colour lands behind the render with 10 droplets, and "Purchased!" stamps. | Notice only. |
| A purchase fails or is cancelled | The dud shake (unchanged). | |
| The bundle card opens | Panel landing with a backing flash. NEW! stamps as today. | Pop ×0.6 → 1, Back. |
| Store buy success | An ink burst in the rarity colour replaces the confetti, and "UNLOCKED!" stamps. The ring stays (D10). | Confetti, ring, slam. |
| Gift picker / gift toast | Panel landing and dry. The gift box lands as a splat instead of bouncing. | Slides; Bounce Out. |

### 4.5 Match HUD

| Moment | New | Today |
|---|---|---|
| A team scores | The score box punches (×1.12). A splat of the team ink bursts behind it with 6 droplets, and the number stamps. | Linear bump ×1.1 + springy 10° kick. |
| A player gets a kill (kill bar) | Their card punches (×1.18), with 4 droplets in their ink. | Bump ×1.2 + springy kick. |
| A new card in the kill bar | It lands (Splat preset). | Back pop 0.55 → 1. |
| Kill banner (Double Splat, …) | It lands as a splat turning in (−18° → its own −3°) and throws 8 droplets. The title stamps at +0.06 s. It holds **still**, then dries out (0.16 s). A chain take-over punches it, throws new droplets and re-stamps the title. | Jelly squash wobble, float, wobble again. |
| 1 minute / 30 s call-out | It lands (Panel preset) in the banner's slot and dries out. | Slides in with Back 1.9. |
| Last 10 s countdown | Each second the number stamps with a small ink flash behind it (red from 3), and the ring punches. | Back pop + pulse. |
| Timer, last 10 s | It stamps each second. | Back pop ×1.35. |
| "+Np" points | It stamps with a small flash behind it. | Back pop ×1.5. |
| Points feed (coins) | The decode is unchanged; its pops become stamps. The kill row's "splash wipe" art stays. | |
| Damage numbers | Unchanged (already punchy), except that the red splat number throws 4 droplets. | |
| An ability becomes ready | The slot punches and throws 3 droplets. Driving one UIScale fixes the double scale. | Back pop ×1.18 on the button. |
| Special prompt pill | It lands (Panel preset) and dries out. | Back pop. |
| Ink warning | It stamps when the message changes. The LOW pulse stays, on the same single UIScale. | Back pop + pulse on two scales. |
| Enemy-ink border | It lands from the edges like the death border (0.2 s), sits still and dries out (0.3 s). | Oozes in, breathes. |
| Toasts, mode toast | Panel landing; dry. | Back pop. |
| Kill feed | unchanged (spring slide) | |

### 4.6 Round end

| Moment | New | Today |
|---|---|---|
| JUDGING title | stamps | pop, Back 2.2 |
| Bars, race, count-up | unchanged | |
| Where the bars meet | A splat burst at the meeting point, with droplets in both inks. | Splash ×0.3 → 1.25. |
| Winner stamp | Lands as a splat, with droplets in the winner's ink. | Back pop. |
| Blob markers | They burst (a splat + droplets) instead of swelling and vanishing. | ×1.35 burst. |
| Ending stamp (TIME'S UP) | stamps | pop curve |
| Results banner (VICTORY! / DEFEAT) | The splat lands (Splat preset), the drops pop as Dots and the title stamps. | Stamps in. |
| Crown | Splat preset | pop |
| Rows | They land (Panel preset) with the stagger they have now. | Slide in from the sides. |
| Map vote | Each vote is a small splat of the voter's colour landing on the card (Dot preset) with 3 droplets. The winning card punches and bursts. | pops |

The match-end plan (`reference/match_end/PLAN.md`) retires the results board anyway. Its new screens use these
presets.

---

## 5. The kit (`Client/UI/InkSplat`)

One ModuleScript with pure children, shaped like UiFx.

**Parts:**
- **`InkSplat.Math`** (pure; the spec tests it): `land(t, preset, sign)`, `dry(t)`, `punch(t)`, `press(t)`,
  `flash(t)`, `burst(t)`, `droplet(t, drop)`, `wipeCover(t, i)`, `revealDiameter(u)` and `clearDiameter(w, h)`.
  Every screen samples these. The frame-stepped HUD screens (SplattedScreen, HudCallouts, JudgeScreen, …) keep
  their own clock, so they stay testable at a fixed time, as today.
- **`InkSplat.Art`:** the five splat ids, the hole art id, and a seeded `pick`.
- **`InkSplat.Droplets`:** a pool of round Frames (UICorner 0.5) for each ScreenGui, in a non-Archivable
  `InkSplatFx` frame on top of that screen. It has a budget per graphics level and is tinted through
  `BackgroundColor3`.
- **`InkSplat.Backing`:** tinted splat ImageLabels placed one ZIndex below a frame, under the same parent, for
  flashes and bursts. Also pooled.
- **The player:** one shared Heartbeat stepper for every effect its screen doesn't step itself. It doesn't use
  TweenService, because the curves are custom and specs need fixed times. Every effect returns a handle with
  `Cancel`, `IsDone` and `Done`, plus `Manual = true` and `StepAt(t)` for specs, like GooWipe today.

**API:**
- `InkSplat.Land(gui, {Preset, Delay, Turn, Droplets, Color, Backing})`
- `InkSplat.Dry(gui, {Delay})`
- `InkSplat.Punch(gui, {Peak, Droplets, Color, Burst})`
- `InkSplat.Stamp(label, {From, Delay, Flash})`
- `InkSplat.Burst(atGui | position, {Color, Size, Droplets})`
- `InkSplat.Flick(dripSet)` and `InkSplat.Flecks(gui, {Count, Color})`
- `InkSplat.Scale(gui)` returns the **one** UIScale the kit drives on a part. If the screen already uses a scale
  (`UiFxScale`, `HudPop`, `EnterScale`, `PolishScale`, `BigText`, …), it adopts that one instead of adding
  another, and multiplies its own factors into it.

**Rules:**
- **Screen fades never undo it.** Today a fade writes its recorded transparencies back when it ends.
  `UiScreens.Transitions` will skip anything under `InkSplatFx` and anything with the `InkSplatFx` attribute.
- **Reduced motion** is read from `UiFx.IsReducedMotion()`. Every effect switches to its fade variant.

**Config:** `ReplicatedStorage.Shared.Config.UiMotionConfig` holds:
- the presets and reactions;
- droplets per graphics level and the wipe numbers;
- the per-screen transition table;
- `Style = "Splat" | "Classic"`.

---

## 6. Code changes, script by script

| Script | Change |
|---|---|
| `Shared.Config.UiMotionConfig` | new |
| `Client.UI.InkSplat` (+ Math, Art, Droplets, Backing) | new |
| `Client.UI.UiFx` | Button press = InkSplat press + burst + droplets. Hover = ×1.04 + flecks. Drips get a new `"Flick"` style, the default in Splat style; `"Run"` and `"Ooze"` stay for Classic. |
| `UiFx.DripMath` | `flickStretch(t)` (pure) |
| `Client.UI.InkSplatter` (+ Timeline) | Retimed cover (Wipe preset, covered at 0.30 s). A new `Clear = "Blast"` (the hole) replaces the drip slide. `SingleColor` for the respawn. `Manual` + `StepAt`. |
| `Client.UI.GooWipe` | Unused in Splat style; kept for Classic. |
| `UiScreens.Transitions` / `ScreenPolicy` | A new kind, `"Splat"`, which the menu screens move to. Skip `InkSplatFx`. |
| `MatchHud` / `RespawnFlow` | In Splat style, the respawn cover is InkSplatter with the Blast. `CoverLead` 0.35. |
| `MatchHud.Ui` | `pop` → Stamp, `bump` → Punch. The signatures stay the same, so ~25 call sites change look with no edits. |
| `Screens.SplattedScreen` | For the Deathscreen layout: `splatFrame(t)`, the hit flash and the glass droplets. Drips stay still, `cardMotion` uses the presets, and there's no idle motion. |
| `Screens.GameplayScreen` | Score and card reactions, timer and points stamps, the enemy-ink border. The wiggle kick is off in Splat style. |
| `Screens.HudCallouts` | Banner, chain, call-out, countdown and prompt on the presets. |
| `Screens.CombatTextScreen`, `AbilityBar`, `InkWarning` | Stamps; droplets on the red number; one UIScale each. |
| `Widgets.JudgeScreen`, `Screens.ResultsScreen`, `Models.ResultsTimeline`, `Screens.MapVotingScreen` | §4.6 |
| `LobbyController.Screens.LobbyScreen` | Intro, exit and VOTE on the presets. |
| `LobbyController.Common` | `wobble` becomes the dud (shake + grey droplets). |
| `LobbyController` | Equip and purchase bursts. New state goes in a table, because the script is at 199 of Luau's 200 locals. |
| `Screens.MonetizationPackScreen`, `StoreButtons`, `GiftPicker`, `GunPreviewScreen` | §4.4 |
| Template: `StarterGui.UI.InkSplatterScreen.Screen` | Two hidden pictures for the Blast: `SplatHole` and its rim. |
| Template: lobby plates | `DripStyle` → `"Flick"` |

---

## 7. Art

| Piece | Source | New upload? |
|---|---|---|
| Splats (5 shapes) | `InkSplatterScreen.Screen.Splat1–5` (Figma Group 324), white and tintable | no |
| The wipe's splat hole | Generated from Splat1, whose body is the roundest: its narrowest valley sits 0.217 of the picture from the centre (Splat2–5: 0.15–0.19), so the hole clears the corners soonest. An opaque 1024² square with the splat cut out. Cleared pixels keep their colour at alpha 0, so no dark seams show. | yes, 1 |
| Rim flash | The same splat in white, with a soft 6 px edge | yes, 1 (or reuse a splat picture; decided at M1) |
| Droplets | round Frames | no |
| Your existing art (death border, card splat, plates, score splats, banner, …) | unchanged | no |

For more variety later, a Figma frame "Ink Splat Kit" could add 3–4 more shapes: a long streak splat for side
entrances and a small round one for pins. The kit picks from whatever is listed in `InkSplat.Art`.

---

## 8. Tests

**New: `UIKit/InkSplat.spec`.** It checks that:
- every preset starts at its size, peaks once at its peak time, never dips under 1 after the peak, and is at rest
  (×1, 0°) at its rest time;
- punch, press, dry and flash end exactly at rest;
- droplets stop, sit, are gone by 1.2 s, and go back to the pool;
- the droplet budget holds per graphics level, and there are no droplets with reduced motion. Reduced motion means
  fades only;
- the scale owner adopts an existing UIScale instead of adding one;
- Transitions leave `InkSplatFx` alone.

**Changed (they pin today's goo numbers):**
- `Hud/SplattedScreen.spec`: the goo-frame and drip-growth tests become splat-frame tests: covered at 0.03 s,
  border at rest by 0.16 s, drips hanging as drawn. New entrance tests, since nothing pins the entrance today.
- `UIKit/InkSplatter.spec`: the clear phase becomes the Blast. The hole passes the corners at 16:9, 19.5:9 and
  4:3 and is done by 0.45 s. Plus `StepAt`.
- `UIKit/GooWipe.spec`: runs only in Classic.
- `UIKit/UiFxOoze.spec`, `Lobby/LobbyDrips.spec` and the drip tests in `UIKit/UiFx.spec`: Classic only, plus new
  Flick tests.
- `Hud/HudScreens.spec`:
  - the score pop: peak 1.12, back to 1 by 0.22 s;
  - the wiggle test: no kick in Splat style.
- `Hud/HudPolish.spec`: the banner and call-out totals. The holds are unchanged.
- `Hud/DeathFlow.spec`: `CoverLead` 0.35.
- `UIKit/UiScreens.spec`: the new `"Splat"` kind; reduced motion turns it into Fade.
- `Hud/ResultsTimeline.spec`, `UI/JudgeScreen.spec`: the banner and splash numbers.
- The screen count stays 14, because no screen is added.

---

## 9. Performance, devices, reduced motion

- **Droplets** are the only effect with many parts.
  - They are pooled frames: at most 40 alive per screen on High, 20 on Medium and 0 on Low.
  - A 10v10 round with a kill every second adds at most about 10–14 droplets a second to the HUD.
- **Cheap to run:** no CanvasGroups (phone cost, as the Transitions note says) and no TweenService churn, just one
  Heartbeat stepper.
- **Input:**
  - Touch has no hover, as today; presses burst.
  - Gamepad selection counts as a hover.
- **Screen sizes:** everything scales with the screen (droplet sizes are in screen height). It gets checked at the
  usual 11 sizes.
- **Reduced motion:** fades only (§2.2).

---

## 10. Build order

| Step | What | Done when |
|---|---|---|
| M0 | With Studio connected: pull every script in §6 with checksums and compare them with the local copies. Capture each effect "before" in Edit mode. | the sources match, or the plan is rebased on them |
| M1 | The kit, the config, the hole art and `InkSplat.spec`. An Edit-mode gallery with each preset on your real parts, frozen at 0, 0.05, 0.09, 0.14 and 0.23 s. | **you OK the look** (screenshots) |
| M2 | The death screen, the one wipe (respawn and deploy) and their specs. | a real splat in a bot round, with a frame log and captures; **your OK** |
| M3 | Buttons, drips → flick, and the lobby entrance, exit, VOTE and dud. | a hover and press playtest |
| M4 | The Splat screen transition; loadouts, editor and shop (equip, purchase), the store card and the gift picker. | each screen opened and closed in a playtest |
| M5 | The HUD: scores, kill bar, banner, call-outs, countdown, timer, points, abilities, ink warning and the enemy-ink border. | a bot round played through |
| M6 | The round end: judge, results and the map vote. | a round end played through to the vote |
| M7 | Reduced motion pass, devices (phone, pad), 10v10 frame time, full suite. CHANGES.md with checksums and re-apply scripts. | the full suite with 0 failed |

---

## 11. Decisions (my recommendation in bold)

| # | Question | Options |
|---|---|---|
| D1 | Scope | **all UI motion on the new tokens, with every gooey effect becoming a splat** / only the gooey effects |
| D2 | Death screen border | **keep your slime border art; it slams in as a splat, then stays still (drips as drawn)** / a new border built from splats, like InkSplatterScreen / keep the goo |
| D3 | Respawn and deploy wipe | **the splats cover, then a splat-shaped hole blasts open (one wipe for both)** / the splats cover, then dry away / keep GooWipe for the respawn |
| D4 | Ink behind frames when they open | **a flash: it lands, then fades, so your designs look as designed once open** / it stays behind the frame / none |
| D5 | Idle motion | **ink is still once it lands: no breathing, bobbing, swaying or kicks. The store keeps its attention loops (chest bob, sparkles, NEW! wobble), and SPAWN keeps its shine** / remove every idle loop / keep all of them |
| D6 | Ink colour outside a match | **each element's own colour (plates, side buttons, shop frame), and your last team ink for wipes** / one menu ink / the deploy palette (8 inks) |
| D7 | Droplets | **on: 10 on High, 6 on Medium, 0 on Low** / fewer / none |
| D8 | Rollback | **a `Style = "Classic"` switch until you're happy, then a cleanup pass removes the goo code** / remove it now |
| D9 | Sounds | **reuse UiSplatIn, UiSplatClear, UiDrip and the button sounds** / new splat sounds |
| D10 | Store success | **an ink burst in the rarity colour replaces the confetti** / keep the confetti |
| D11 | Showroom TV transition | **keep it (it's a TV, not ink)** / a splat wipe |
| D12 | The 3D death goo burst plan (`death_vfx`, not built) | **leave it as its own plan** / make it a splat burst too |

---

## 12. Risks and gotchas

- **Fades undo transparencies.** A screen fade writes the transparencies it recorded back when it ends. The kit's
  parts are excluded (§5). Template parts get placeholder transparencies at bind time, never mid-fade.
- **One UIScale per object.** The kit adopts the existing scale. Big text above 100 px keeps its `BigText`
  UIScale, and the kit multiplies into it.
- **Shared scripts.** Other sessions edit GameplayScreen, MatchHud, UiFx, SplattedScreen and LobbyController
  (199 locals). Announce each edit, check the checksum before every push, and rebase on fresh pulls.
- **InkSync / Rojo can overwrite Studio-only edits.** Keep `code/` copies and a re-apply script for each step.
- **Timed specs need Studio to be drawing.** Specs that time tweens use the NumberValue drawing probe.
- **Many specs pin today's numbers.** Each step updates its specs in the same push.
- **Captures lag.** Play-mode captures run 5–8 s behind, so judge motion from Edit previews at fixed times plus a
  frame log.
- **Profile writes.** Playtests write to the Studio test profile only. I'll tell you after match playtests.
