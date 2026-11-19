# Gameplay HUD redesign: plan and preview

Written 2026-10-11 for the WIP place (116196356143708). **Nothing in WIP has been changed.** This is the plan,
plus pictures and videos of the result, for you to approve before anything is built.

Your request:
> Create a Plan on to redesign the entire Gameplay HUD (Please show me images & videos of how it'll look before
> implementing) 1. Make sure the UX is easy to read for the player 2. Animate/Tween also add effects all the frames
> 3. Make sure to use all the current frames/design that we have within the Gameplay

How I read it:
- **"Use all the current frames/design"** means every frame in today's match HUD stays, in the art it has now.
  Nothing is removed and no new art is needed. All the new effects reuse art the game already has: the five white
  splats, the droplets, the shine overlays and the kill-feed shine.
  (Your Figma "Gameplay HUD" page also has jelly frames that aren't in the game yet: Orange Bar Frame, Orange Pill
  Frame, Pink Bubble Frame, Glass Card, the jelly bars and orbs. They are **not** used here. D11 asks whether you
  want them in a second pass.)
- **The layout you already tuned stays.** Your notes on it:
  - the top bar and kill bar are "perfect" (10-09);
  - Double Splat sits right under the kill bar (10-06);
  - call-outs show in front of it and the countdown on top of everything (10-07);
  - the map card stays bottom-left (10-06);
  - one key column, with Lobby above Settings (10-06, 10-11);
  - the points feed sits beside the crosshair (10-08);
  - the gun list (10-08);
  - the abilities line up with the health bar and the grenade/leaderboard bar (10-08);
  - your HP number style (10-10);
  - the 1/4-speed ink-splat motion (10-09).
- **So the redesign has three parts:** a readability pass (§1), one motion language on every frame (§2), and a
  build that touches only current frames (§3).

## Preview

| What | Where |
|---|---|
| **Interactive preview**: play each scene, scrub it, slow it down, compare before and after | https://claude.ai/artifact/PBMCbnnW5i5F1CebGxaebA (private; source `preview/index.html`, rebuilt by `python3 preview/build.py`) |
| **Videos** (1080p, 30 fps, game speed) | `media/hud_redesign_intro.mp4` (match start), `_fight.mp4` (firefight), `_clock.mp4` (1 minute, 30 s, last 10 s), `_respawn.mp4` (splatted and respawn) |
| **Stills** | `media/stills/`: `before_*` / `after_*` pairs at the same instant (Double Splat, special ready + low HP, countdown, a calm moment), plus `after_match_start_assembling`, `after_one_minute`, `after_special_cooldown`, `after_weapon_switch`, `after_respawn_reveal` |

**How the preview was made.** It is a canvas renderer (`preview/src/*.js`) that draws the HUD from:
- **the live template:** every part's position, size, colour, stroke and text were dumped from
  StarterGui.UI.GameplayHUDScreen today (`inventory/`). Each picture is the exact file that was uploaded for it,
  found through the asset ids.
- **real game frames:** captured today in a short playtest, with the HUD hidden on my client only. That gave the
  backgrounds, the seven gun sketches and the players' headshots.
- **the game's font:** FredokaOne, from Studio's own font folder.
- **the game's motion maths:** the InkSplat kit's curves, ported number for number (`land`, `dry`, `punch`,
  `burst`, `drops`, `drop`), at its TimeScale 4.
- **the live code's colours:** the ink shading of UiFx.Gradient (Amount 0.18), the health colours
  (HEALTH_STOPS), and the kill-feed and roster colours.

**What is approximate:**
- the droplets' look (round ink drops);
- the minimap (a frozen capture);
- where the damage numbers sit (placed by hand on the enemy in the background);
- the death screen, which isn't part of this plan, so the preview dims the view instead.

---

## 1. Readability pass

Everything stays where it is; what changes is what wins your eye. Before/after pairs are in `media/stills/`.

| # | Change | Why | Parts |
|---|---|---|---|
| R1 | **Key column on pills.** Lobby L / Settings K / Inspect V each get a dark pill, the same style as the bottom key bar. Labels go from 35 to 30 px and caps from 46 to 36 px, still right-aligned at x 1888, still Lobby above Settings. | The column was big white text with no backing. It read louder than the gun list, and its labels sat on bright walls. | `Controls.*Key` |
| R2 | **Size follows importance.** "FIRST TO 100!" and "TEAM DEATHMATCH" go from 37 to 30 px, and the ability plates shrink to x0.85, still sitting on the same bottom line. | The scores and the clock lead the top bar. The plates were the biggest dark blocks on screen, in the low middle of your view. | `Top.GoalLabel`, `ModeLabel`, `Abilities` |
| R3 | **States you can read at a glance:** | | |
| | (a) A splatted player's whole card turns grey; today only the photo greys under the X. | You can count who's down on each team without reading. | `Top.Roster.*` |
| | (b) Your own card gets a white ring and is x1.08 (its numbers are already yellow). | You find yourself in the kill bar at once. | `Top.Roster.*` |
| | (c) Guns not in hand are white at 62 % with a dark edge (today: grey at 35 %, which vanished on white floors). | You can see what's in slots 2 and 3. | `WeaponPanel.Slot*` |
| | (d) "Grenade" greys out while you can't afford it (InkCost 50, half the tank) and pops back when you can. There is **no** notice: the reverted "OUT OF GRENADES" stays gone. | It stops dead G presses. | `KeyBar.GrenadeShortcut` |
| R4 | **Soft scrims:** a light dark fade behind the top bar (30 % at the top edge, nothing by y 300) and behind the bottom row (26 % at the bottom edge, nothing above y 860). | White text over a bright sky or white floors. | new full-screen gradient frames, behind everything |
| R5 | **Kill feed: 4 rows** (5 today). | Less text on the right edge during big fights. | `KillFeed` |
| R6 | **Low health is loud.** At 30 % or less the HP number pulses and turns pink-red, and red ink edges pulse at the screen's sides (they get deeper as you drop). Your HP number keeps its look: a little see-through, no stroke. | Today a red sliver at the far bottom-left is the only sign. | `HealthBar`, new `LowHealthEdge` |
| R7 | **The clock warms up.** The timer splat tints toward red over the last 30 s and is red in the last 10, where its number stamps every second. | Your eye catches the time running out without reading it. | `Top.TopBar.Timer` |

**Unchanged on purpose:**
- positions and sizes of the top bar, kill bar, kill feed, banner slot, crosshair, points feed, gun list, key bar,
  health bar and map card;
- all colours and fonts;
- the touch layout (its `TouchPosition` / `TouchSize` attributes);
- the points feed, made live today by the points feed session (the preview shows its new version);
- the death screen, map screen, leaderboard and match end.

---

## 2. Motion: one language on every frame

It builds on the ink-splat kit you already approved (`Client.UI.InkSplat`). A part arrives like ink thrown at the
screen: it hits, overshoots once, throws droplets, then **sits still**. It leaves by drying: it shrinks a little
while fading. One new rule splits motion into two kinds:
- **Decoration** (entrances, banners, scores, the kill bar, call-outs) plays at the kit's **1/4 speed**, as all
  in-game splat motion does now (TimeScale 4).
- **Feedback** you act on plays at **full speed**: the crosshair, health hits, ammo, key presses and gun switches.
  At 1/4 speed a hit marker would land after the next shot (D9).

**Kit presets at game speed:**

| Preset | Used for | Path | In game |
|---|---|---|---|
| Splat | ink art: score splats, timer, banner | ×0.2 → ×1.12 → ×1, turning 24° → 0 | 0.92 s |
| Panel | frames that hold things: pills, plates, cards, call-outs | ×0.6 → ×1.04 → ×1 | 0.96 s |
| Stamp | numbers, names, titles | ×1.6 → ×0.96 → ×1 | 0.72 s |
| Dot | small things: roster cards, the reticle, key caps | ×0 → ×1.15 → ×1 | 0.56 s |
| Punch | a reaction on screen | ×1 → ×1.12 → ×1 | 0.88 s |
| Dry | leaving | shrinks to ×0.85 while it fades | 0.64 s |
| Burst | ink bursting behind a part | ×0.35 → ×1.12, fading | 1.6 s |

### Every frame

**Top bar**

| Frame | Arrives (match start / respawn) | Reacts | Attention | Leaves |
|---|---|---|---|---|
| `Top.TopBar.Timer` | Splat, first | **1:00 / 0:30:** punch. **Last 10 s:** the number stamps every second (from ×1.4) and the splat goes red. | warms toward red over the last 30 s | — |
| `TopBar.LimeScore` / `MagentaScore` | Splat, 0.16 s after the timer, turning in from either side | **a point:** punch ×1.12 + ink burst + 6 droplets + number stamp (live today). **New:** when the lead changes, one shine sweeps across the new leader's splat. | none (the idle sway stays off) | — |
| `GoalLabel`, `ModeLabel` | Stamp, after the scores | — | — | — |
| `Top.Roster` cards | Dot, one by one from the middle outward, 0.05 s apart | **a kill:** punch ×1.18 + 4 droplets (live). **New: splatted:** the card greys in 0.25 s, the X stamps (from ×1.8) and 4 droplets in the splatter's ink. **New: back in:** the X dries, colour returns, punch ×1.14. **Rank change:** cards slide to their new slot in 0.35 s (live). | your ring | — |

**Events**

| Frame | Arrives (match start / respawn) | Reacts | Attention | Leaves |
|---|---|---|---|---|
| `KillFeed` rows | — | a row springs in from the right (live). **New:** one shine across it as it lands. Your own splats keep the yellow outline. Older rows step down. | — | after 6 s, out in 0.17 s (live) |
| `KillBanner` (Double Splat …) | — | lands turning −18° → its tilt, 8 green droplets, title stamps; a chain punches and re-stamps (live) | holds still 1.55 s | dries (live) |
| `Callout` (1 Minute / 30 Seconds / Quest Complete) | — | **new:** Panel landing, then the text stamps (replaces the Back slide) | holds 2.6 s | dries |
| `Countdown` (last 10 s) | **new:** Panel landing at 10 s | the number stamps every second (from ×1.45) and the ring punches; red gradient from 3 | — | at 0 the match-end show takes over |
| `SpecialPrompt` (Special Ability! Press F, GO!, mode toasts) | **new:** Panel landing | — | **new:** a soft shine every 2 s while the special waits for F | dries |
| `ToastSlot` | stays unused, as today (toasts go to the pill) | | | |

**Aim area**

| Frame | Arrives (match start / respawn) | Reacts | Attention | Leaves |
|---|---|---|---|---|
| `Crosshair.Reticle` | Dot, last (you're live) | **new, full speed:** each shot kicks it ×1.07 for 0.09 s; a hit pops it ×1.16 with a white flash (0.16 s); a splat flashes it red, ×1.26 (0.42 s) | — | dries with you |
| `Crosshair.InkTank` (magazine) | fades in on the first shot (live) | drains per shot; a reload rises to the Ready line (live) | pulses red below 25 % (live) | fades 2 s after the last use (live) |
| `Crosshair.AmmoSlot` (RELOADING) | **new:** stamps in, with a progress line under it | — | — | fades |
| `CombatTextScreen.DamageNumbers` | — | pop, +22 % per hit, red on the splat (live). **New:** the red number throws 4 droplets (agreed with the points feed session first: it owns this screen's code). | — | live |
| `CombatTextScreen.PointsFeed` | — | **live since today** (the points feed session, `reference/points_feed_motion`): 0.72×, top-left (1100, 596) below the crosshair line, the splash in the victim's ink, the number stamps, the splash shoots out and throws droplets, the name decodes, rows slide in, a second splat combos (running total, rows swap) | dims to 60 % after 0.9 s | leaves 2.4 s after the last event. **This plan doesn't change it.** The preview shows it as it is now. |
| `IncomingShot` (damage arrows) | — | live: in the attacker's ink; they follow the attacker 2 s, linger 6 s | — | live |
| `EnemyInkBorder` | **new:** lands from the edges, ×1.3 → ×1, no overshoot (replaces the squeeze fade) | — | still (no breathing) | dries outward |

**Bottom of the screen**

| Frame | Arrives (match start / respawn) | Reacts | Attention | Leaves |
|---|---|---|---|---|
| `HealthBar` | **new:** Panel landing, then the fill pours in from empty with the number counting up | hit line and ghost drain (live). **New:** the HP number flashes red and pops ×1.12 for 0.3 s. A heal rises with one shine along the fill. | **new:** low-HP pulse + red edges (R6) | dries when splatted |
| `Abilities` 1–3 | **new:** Panel landings, 0.08 s apart | **new: ready:** the icon turns white, punch ×1.12, a shine across it, 5 white droplets, F cap pops. **Use:** press 0.93 → 1.06 → 1, a burst of your ink behind it, the shade snaps full. **Lock 5…1:** the grey shade drains (live); each number stamps (new). | — | dry when splatted |
| `Abilities.Ability1Btn.KeyHint` (F) | Dot | **new:** the cap sinks into its shadow while F is held | pops when the special is ready | — |
| `WeaponPanel` | **new:** slides in from the right edge (Panel) | **switch:** the plate slides (live, Quint 0.2 s), the guns grow or shrink (live, Back 0.22 s). **New:** a shine across the plate, the name stamps, and the slot's number flashes yellow. | — | dries when splatted |
| `KeyBar` (Grenade G, Leaderboard TAB) | **new:** Panel landing | **new:** caps sink while held. **Throw:** "Grenade" punches. **Can't afford:** it greys out, then pops back (R3d). | — | dries when splatted |
| `Controls` (Lobby L, Settings K, Inspect V) | **new:** pills land one by one, top to bottom | **new:** caps sink while held. Lobby's "Leave?" / "In combat" states stay as built. | — | stays (you can still open Settings while splatted) |
| `Minimap` (card, MAP pill, M cap) | **new:** Panel landing; the MAP pill stamps; one shine across the card | **new:** the M cap sinks while held | — | stays |
| `EnemyHealthbar` / teammate bars (over heads) | unchanged (already animated: drain, ghost, flash) | | | |
| `Loadout` (touch slot row) | same as the abilities | same as the abilities | | |

### Sequences
- **Match start** (Intro → Playing), about 2.1 s, then GO!:
  - timer;
  - scores at +0.16 s;
  - labels at +0.34 s;
  - kill bar at +0.4–0.85 s, from the middle out;
  - health bar at +0.56 s, which then fills;
  - abilities at +0.64 s, 0.72 s and 0.80 s;
  - gun list at +0.7 s;
  - key bar at +0.86 s;
  - key pills at +0.92–1.08 s;
  - map card at +0.96 s;
  - crosshair at +1.22 s.
- **Splatted:** the reticle, gauge, health bar, abilities, gun list and key bar dry out together, about 0.7 s. The
  top bar, kill feed, map card and key column stay up. Then your death screen plays, unchanged.
- **Respawn:** under the SplatWipe's reveal:
  - the reticle pops;
  - the health bar re-lands and pours full;
  - the abilities land one after another, showing their 5 s lock;
  - the gun list and key bar land.

---

## 3. Built only from current frames

| Live part (`GameplayHUDScreen.Screen.…`) | Redesign |
|---|---|
| Top (TopBar: LimeScore, Timer, MagentaScore; GoalLabel; Roster ×10) | kept; R2 labels, R3 cards, R7 timer heat, motion |
| ModeLabel | kept; R2 |
| KillFeed (Kill1, Kill2 templates) | kept; R5, motion |
| Crosshair (Reticle, InkTank, Points, AmmoSlot) | kept (Points stays unused, as since 10-10); motion |
| Controls (LobbyKey, SettingsKey, InspectKey; EmoteKey and SlideKey stay hidden) | kept; R1 pills, motion |
| WeaponPanel (Highlight, Slot1–3) / Loadout (touch) | kept; R3c, motion |
| KeyBar (ModeBar, Grenade, Leaderboard) | kept; R3d, motion |
| Abilities (Ability1–3Btn) | kept; R2 ×0.85, motion |
| HealthBar (Fill, Flash) | kept; R6, motion |
| Minimap (Card, MapScreen, Gloss, Pill, Keycap) | kept; motion |
| KillBanner, Callout, Countdown, SpecialPrompt, ToastSlot | kept; motion |
| EnemyInkBorder, IncomingShot, EnemyHealthbar | kept; motion (EnemyInkBorder) |
| Actions (hidden since 10-08) | kept hidden |
| CombatTextScreen (DamageNumbers, PointsFeed) | kept; the points feed is the new live one (not changed here); red-number droplets only |
| **New, native, no art** | LowHealthEdge and the two scrims (UIGradient frames); your-card ring (a UIStroke on the Well); key pills (the KeyBar's pill style) |
| **Art reused for effects** | InkSplatterScreen Splat1–5 (bursts), DropletBase (droplets), the kill feed / key bar shines (sweeps) |

---

## 4. Build plan (if you OK the look)

| Step | What | Done when |
|---|---|---|
| M0 | Pull each script below at its checksum. Coordinate with the points feed session (CombatTextScreen, MatchHud, HudScreens.spec). Capture the live HUD "before" at 11 sizes. | sources match the local copies |
| M1 | **Template draft** `Drafts.GameplayHUDScreen_Redesign`, a copy of the live screen with: the key pills, the label sizes, the abilities at ×0.85, the ring stroke, the scrims, the low-HP edge frame and the `Redesign = true` attribute. Built by `build_draft.lua`, which refuses to overwrite. | 11 sizes: nothing off-screen, no new overlaps; **your OK on Edit captures** |
| M2 | **Readability code** in GameplayScreen: grey dead cards, ring, idle guns, grenade state, low-HP pulse and edges, clock heat, feed max 4. All of it reads the `Redesign` attribute, so the old screen still works. | HudScreens / HudPolish specs updated and passing |
| M3 | **Motion**, a new `MatchHud.Screens.HudMotion`: the intro, dry and re-land orchestration on InkSplat, plus keycap presses, ability ready/use, gun-switch shine and stamp, feed shine, lead shine, enemy-ink landing, call-out / countdown / prompt on the kit. It drives one UIScale per part and adopts the existing ones (`HudPop`, `HudCard`, `HudStamp`, `InkScale`), so no part gets two. | new `Hud/HudMotion.spec`: curves at fixed times, reduced motion = fades, the droplet budget |
| M4 | Touch and gamepad pass (the touch layout's positions don't change; check the motion on the slot row and pads' glyphs on the caps) | Device "Touch" / "Gamepad" previews |
| M5 | Full suite, with Studio drawing | 0 failed |
| M6 | Bot-round playtest: a frame log and captures. Then you decide; **swap live**: the old screen goes to `Drafts.GameplayHUDScreen_PreRedesign`. | your OK |

**Scripts touched:**

| Script | Change | Newest local copy |
|---|---|---|
| `MatchHud.Screens.GameplayScreen` | R2/R3/R5/R6/R7 + hooks for HudMotion | `lobby_button/code/GameplayScreen.after.lua` (1205184646) |
| `MatchHud` | creates HudMotion; passes intro / dry / re-land cues (MatchPhase, death, RespawnFlow) | live is now 2390843645 (the points feed session's edit); re-pull it |
| `MatchHud.Screens.HudCallouts` | call-out, countdown and prompt on the kit; prompt shine | `quests/code/client/after/HudCallouts.lua` (1789713235) |
| `MatchHud.Screens.AbilityBar` | ready / use / stamp | `ability_icons/code/AbilityBar.lua` (3998900689) |
| `MatchHud.Screens.CombatTextScreen` | red-number droplets only. Ask the points feed session first: its new code drives the feed's scales every frame. | live 3535556861 (new points feed) |
| `MatchHud.Screens.HudMotion` | new | — |
| `Client.UI.InkSplat` | none (Press joins its pure curves) | `ui_motion/build/new/InkSplat.lua` (477999377) |
| Template `GameplayHUDScreen` | M1 draft, then the swap | inventory in `inventory/` |
| Specs | HudScreens, HudPolish, TouchLayout, new HudMotion | |

**Rollback:** the swap is reversible. Put `Drafts.GameplayHUDScreen_PreRedesign` back, or set `Redesign = false` on
the screen. `MotionStyle = "Goo"` keeps working as before.

---

## 5. Decisions (my recommendation in bold)

| # | Question | Options |
|---|---|---|
| D1 | Scope | **readability pass + motion on every frame, your current layout** / also regroup the bottom into one "player dock" (health above the abilities) |
| D2 | Key column | **dark pills like the key bar** / keep plain text + caps |
| D3 | Splatted players in the kill bar | **whole card greys** / X + grey photo only (today) |
| D4 | Your own card | **white ring + ×1.08** / yellow numbers only (today) |
| D5 | Scrims behind the top bar and bottom row | **on, light** / off |
| D6 | Low health | **number pulse + red edges** / number pulse only / off |
| D7 | Kill feed rows | **4** / 5 |
| D8 | Grenade when you can't afford it | **greys out, no notice** / no change |
| D9 | Speed | **decoration at the kit's 1/4 speed, feedback at full speed** / everything at 1/4 |
| D10 | Match start | **the 2 s HUD assembly** / a plain fade |
| D11 | The unused jelly frames on your Figma "Gameplay HUD" page | **a separate pass after this one** / pull them in now |
| D12 | Your 10-09 note "remove +100p, and the last seconds" | was read as "leave the +Np pop and the last-seconds countdown alone". Since then the +Np pop was removed on 10-10, and this plan animates the countdown. Confirm the countdown stays. |

---

## 6. Risks
- **Shared scripts.**
  - The points feed session made its new feed live today: CombatTextScreen 3535556861, MatchHud 2390843645, and
    HudScreens.spec changes in its CombatTextScreen block. This plan builds on those versions and leaves the feed to
    it.
  - Re-pull every script and check its checksum before each push.
- **Fades undo transparency** (UiScreens.Transitions). New parts get their placeholder transparency when they're
  built, never mid-fade. HudMotion's droplet layer carries the `InkSplatFx` attribute.
- **One UIScale per part.** HudMotion adopts the existing scale instead of adding a second one.
- **Frame time.** Droplets are pooled frames: at most 40 alive on High, 20 on Medium, none on Low. No CanvasGroups.
  The shines are a single gradient on a copy, as UiFx.Shine does.
- **Timing specs need Studio drawing.** Use the NumberValue probe.
- **InkSync can overwrite Studio-only edits.** Keep local copies plus re-apply scripts in `code/`.

---

## Tools (reusable for later previews)
- `preview/src/engine.js`: the InkSplat port, tinting like UiFx.Gradient, Roblox-style TextScaled text.
  `hud.js`: every HUD section, with `REDESIGN` / `BEFORE` flags. `scenes.js`: timed events.
- `tools/record.mjs`: headless Chrome over the DevTools protocol. `stills <dir>`, `frame <scene> <t> <mode> <file>`
  and `video <scene> <dir> [fps] [mode]`.
- `tools/mp4.swift` → `tools/mp4`: frames → H.264 MP4 (there is no ffmpeg on this Mac).
- `tools/render_all.sh [scenes…]`: every scene → `media/hud_redesign_<scene>.mp4`.
- `tools/pageshot.mjs`: a full-page screenshot of a local HTML file at a given width.
- `captures/`: today's clean backgrounds (HUD hidden), gun sketches on magenta, headshots.
  `inventory/`: the live template dump (`*.json`, `*.tree.txt`).
