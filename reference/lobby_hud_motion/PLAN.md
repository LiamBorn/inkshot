# Lobby HUD motion & readability: plan and preview

Written 2026-10-12 for the WIP place (116196356143708). **Nothing in WIP has been changed for this plan.** The screen
it's about is the LobyHUD import from earlier today, `StarterGui.UI.Drafts.LobbyHUDScreen` (Enabled = false, not
live; see `../lobyhud_export/README.md`). This is the plan, plus pictures and videos of the result, for you to
approve before anything is built.

Your request:
> Create a Plan on to animation/tweening & adding effects to the entire Lobby HUD (Please show me images & videos of
> how it'll look before implementing) 1. Make sure the UX is easy to read for the player 2. Animate/Tween also add
> effects all the frames 3. Make sure to use all the current frames/design that we have within the Gameplay.
> This is just a test run, if the redesign looks good with the animations & effects then id like to implement it.

How I read it:
- **"The entire Lobby HUD"** is the LobyHUD design: SPAWN, the hotbar (Loadout, Inventory, Shop, Gamemodes, Pass),
  the gem and coin counters and the Players list. It also covers the two runtime parts the lobby code adds to whichever
  lobby screen is live: the settings gear and the "… coming soon" notice.
- **"Use all the current frames/design that we have within the Gameplay"** means every LobyHUD frame stays, in the art
  and place it has on your Figma Gameplay HUD page. No new pictures. The effects reuse what the game already has:
  - the InkSplat kit's curves at TimeScale 4;
  - the five white splats (bursts) and the kit's round ink droplets;
  - UiFx's shine (today's SPAWN shine);
  - the match HUD's keycap look;
  - your card's yellow-and-ring style from the kill bar.
- **Today's lobby behaviour carries over** (`../group367_live/CHANGES.md`):
  - SPAWN's prompts (Press F / Press X / Tap, Spawning...). Today's "Next round..." state is dropped: SPAWN can always
    be pressed (your call, 2026-10-12);
  - GAMEMODES turning into VOTE during a map vote;
  - the "coming soon" wobble and notice;
  - the coin count-up;
  - gamepad selection starting on SPAWN;
  - reduced motion.

## Preview

| What | Where |
|---|---|
| **Interactive preview**: play each scene, scrub it, slow it down, switch "Today" / "Plan", drag a before/after split, phone comparison | https://claude.ai/artifact/C46Tw9JKGD8eoq8vnBBhtZ (private; source `preview/index.html`, rebuilt by `python3 preview/build.py`) |
| **Videos** (1080p, 30 fps, game speed) | `media/lobby_hud_open.mp4`, `_hover.mp4` (mouse + gamepad), `_drip.mp4` (hovering SPAWN: the drops underneath drip), `_events.mp4` (coins, badges, players), `_spawn.mp4`, `_back.mp4` (back from a menu), `_vote.mp4` |
| **Stills** | `media/stills/`: `before_*` / `after_*` pairs at the same instant (rest, hover on Shop), `phone_before` / `phone_after` (844 × 390), and `after_*` moments (opening, idle shine, soon notice, gamepad, coins, badge, rank up, vote, SPAWN press, HUD drying) |

**How the preview was made.** It's a canvas renderer (`preview/src/*.js`) that draws the screen from:
- **the import itself:** `parts.js` is generated from `../lobyhud_export/plan.lua`, the same part list the Studio
  builder used. Every part's centre, size, colour, stroke, text and picture is there, and each picture is the exact
  PNG that was uploaded. So "Today" is the screen as built in WIP.
- **your Figma frame's own background** (the baseplate picture, 708:147).
- **the game's font:** FredokaOne, from Studio's font folder.
- **the game's motion maths:** the InkSplat kit (`engine.js`, the same port the match HUD plan used).
- **the live settings gear art** (`LobbySettingsBtn` Face / Drip, from Roblox's thumbnail service).

**What is approximate:**
- the droplets' look (round ink drops);
- the "coming soon" notice (today's LobbyNotice is a runtime label; drawn here as a dark pill above SPAWN);
- the deploy splatter after SPAWN (unchanged by this plan, sketched with lime splats);
- the player names and numbers (examples).

---

## 1. Readability

| # | Change | Why | Parts |
|---|---|---|---|
| R1 | **SPAWN shows its key.** A keycap sticker on the jelly's top-right, tilted −8°: **F** on keyboard, **X** on a gamepad, none on touch (you tap SPAWN). It uses the match HUD's keycap look, built from native frames. | Today's lobby has a "Press F" pill under SPAWN; this design has no place for one. | new `SpawnBtn.Keycap` |
| R2 | **SPAWN answers in its title.** SPAWN can always be pressed: a player is always allowed to join, so there is no "unavailable" state. After a press the title stamps to SPAWNING... while the lobby clears. | Today's "Spawning..." pill text needs a home; the stamp shows the press was taken, so nobody presses twice. | `SpawnBtn.Title` |
| R3 | **One selected look for mouse and pad.** The button lifts 8 px and grows ×1.1, its jelly wobbles, the bubbles drift out and the title turns yellow. It replaces UiFx's ×1.04 and selection ring on these buttons; other screens keep UiFx's defaults. | From across the room on a TV you can tell which button is selected. | hotbar buttons, `SpawnBtn`, `AddBtn` |
| R4 | **Your row stands out.** Your name and number turn yellow and the plate gets a white outline. Rows sort by the number and slide when the order changes. | You find yourself in the list at once (the same idea as your card in the match kill bar). | `Players.RowN` |
| R5 | **A calm screen.** At rest only SPAWN moves (breathing, bubbles, its 2 s shine). Everything else is still unless you point at it or it changes. One badge nudges about every 6 s, never two at once; a + button shines every 8 s. | Motion pulls the eye. It should pull it to SPAWN. | all |
| R6 | **A soft fade under the bottom row:** nothing above y 760, 32 % dark at the bottom edge. | White titles over the bright floor of the walkable lobby plate. | new `Scrim` (a UIGradient frame) |
| R7 | **The settings gear moves.** It goes just left of the Players list, at (1428, 110) and ×0.8. Today's spot, (1787, 101), sits on the list's heading. | It would cover "Players" and the trophy. | runtime `LobbySettingsBtn` |
| R8 | **Phones get a readable list.** On short screens (height under 500 px) the list grows ×1.45, shows the top 3 plus you, and keeps below Roblox's top bar. | Every section scales by the short side: on an 844 × 390 phone the rows are about 7 px tall and the heading sits in the top bar's zone. | `Players` |
| R9 | **Badges mean something.** A badge counts real new things and hides at 0. It pops in when something arrives and dries away once seen; above 9 it shows "9+". Buttons that are still "coming soon" show none. | A "2" that never changes trains players to ignore badges. | `*.Badge` |

**Unchanged on purpose:**
- the position, size, colour and font of every LobyHUD frame (except the gear, R7, and the phone list, R8);
- the deploy splatter after SPAWN;
- the screens the buttons open;
- reduced motion: UiFx's rule, fades only, no idle motion and no droplets.

---

## 2. Motion: one language with the match HUD

A part arrives like ink thrown at the screen: it hits, overshoots once, throws droplets, then **sits still**. It
leaves by drying: it shrinks a little while fading. As in the match HUD plan (its D9, which you approved):
- **decoration** (the opening, events) plays at the kit's **1/4 speed** (TimeScale 4);
- **feedback** to what you do (hover, press, keys, the "coming soon" wobble) answers at **full speed**.

| Preset | Used for here | Path | In game |
|---|---|---|---|
| Splat | the jellies: SPAWN and the five hotbar splats | ×0.2 → ×1.12 → ×1, turning 24° → 0 | 0.92 s |
| Panel | hotbar plate, coin bars, list heading, notice | ×0.6 → ×1.04 → ×1 | 0.96 s |
| Stamp | titles, counters, scores, badge numbers | ×1.6 → ×0.96 → ×1 | 0.72 s |
| Dot | bubbles, icons, badges, key hint, gear | ×0 → ×1.15 → ×1 | 0.56 s |
| Punch | coins, badge, score | ×1 → ×1.12 → ×1 | 0.88 s |
| Dry | leaving | shrinks to ×0.85 while it fades | 0.64 s |
| Press | a click / tap / key | 0.93 → 1.06 → 1 | 0.26 s (full speed) |

### Every frame

| Frame (`LobbyHUDScreen.Screen.…`) | Arrives (opening) | At rest | Hover / select / press | Events | Leaves (SPAWN) |
|---|---|---|---|---|---|
| `Hotbar.Plate` | Panel, rising 50 px, first (+0.04 s) | still | — | — | sinks 36 px and dries |
| `Hotbar.Categories.<Btn>.Blob` | Splat from the middle out: Shop +0.12 s, Inventory / Gamemodes +0.22 s, Loadout / Pass +0.32 s; turning ±24°, alternating; 4 droplets of its ink | still | **hover / select:** the button lifts 8 px and ×1.1, the jelly wobbles (7 % squish, 0.6 s). **Press:** 0.93 → 1.06 → 1, its ink bursts behind it, 5 droplets. **Coming soon:** wobble ±7° + the notice (as today) | — | dries, outer buttons first |
| `….Blob.Bubble1–4` | Dot, one after another | still | drift out 5 px and bob | — | with the button |
| `….Blob.Body / Rim / Swirls` | with the Blob | still | one shine across the Body on hover | — | — |
| `<Btn>.Icon` | Dot with a small hop | still | tilts −7° and settles, ×1.04 | — | — |
| `<Btn>.Title` | Stamp | — | turns yellow | **vote:** Gamemodes → "Vote" and hops (today's hop) | — |
| `<Btn>.Badge` (Dot, Count) | Dot + 3 red droplets | one nudge ×1.16 at a time | — | **new:** pops in (from 0) or the number stamps, the dot punches, 3 droplets. **Seen:** dries away. **Vote:** counts the seconds, each one stamped | — |
| `SpawnBtn.Blob` | Splat, the biggest (+0.46 s), lime ink bursts behind it, 8 droplets | breathes: a 1.6 % squish, 2.2 s | **hover:** wobble + ×1.06. **Press (F / click / tap / X):** 0.93 → 1.06 → 1, a lime burst, 10 droplets | — | dries last |
| `SpawnBtn.Blob.Bubble1–4` | Dot, one by one | each bobs 3 px on its own clock (1.7–3.3 s) | drift out 7 px | — | — |
| `SpawnBtn.Blob.Bubble5–6` (the two drops under SPAWN) | Dot, one by one | bob 3 px | **drip the whole time SPAWN is hovered or gamepad-selected** (2026-10-12, your request). Each drop stretches down out of the jelly to ×1.6, its top staying tucked under the body. A droplet (the drop's own picture at ×0.6) lets go and falls behind the hotbar, then the drop snaps back to ×0.78, wobbles and swells a little before the next one. 1.4 s a cycle, full speed; Bubble6 starts 0.1 s after the hover, Bubble5 half a cycle later, so a drop falls about every 0.7 s. Off SPAWN they spring back to rest in 0.3 s; droplets already falling finish. They stop once SPAWN is pressed; none with reduced motion. | — | — |
| `SpawnBtn.Blob.Body / Swirls` | with the Blob | today's shine (0.8 s every 2 s); the swirls drift 2 px | — | — | — |
| `SpawnBtn.Title` | Stamp | — | turns yellow | pressed: SPAWNING... stamps in | — |
| `SpawnBtn.Keycap` (new) | Dot, after SPAWN | still | sinks while F is held (the match HUD's key caps) | hidden on touch | with SPAWN |
| `Currency.Gems / Coins` | Panel sliding in from the left 60 px (Coins 0.1 s later); icon Dot; counter Stamp; + Dot | still; the + buttons shine every 8 s, 4 s apart | **+ hover:** ×1.12 and the + turns 90°. **Press:** droplets of its colour. **Coming soon:** wobble + notice | **coins:** the coin spins (3 flips, 0.7 s), the number rolls up (0.6 s, as today), the bar punches ×1.06, its rim flashes, 5 gold drops | slides out left and dries |
| `Players.Heading` | Panel sliding in from the right; the trophy pops | still | — | — | slides out right and dries |
| `Players.Row1…` (one per player, from the Row1 template) | spring in from the right, 0.06 s apart | still | — | **score:** the number stamps, the row punches ×1.04 and flashes white. **Rank change:** rows slide to their slot in 0.35 s; the rising row steps 22 px to the left as it passes, so the names never overlap. **Join:** springs in + flash. **Leave:** dries, the rows below close up. | with the list |
| `LobbySettingsBtn` (runtime) | Dot | still | UiFx, as today (hover, press, drips) | — | dries |
| `LobbyNotice` (runtime) | Panel at full speed, above SPAWN | holds 1.9 s | — | — | dries |
| `Scrim` (new) | fades in 0.5 s | still | — | — | fades out |

### Sequences
- **Opening** (first arrival, and back from a match), about 2.2 s to rest:
  - bottom fade, hotbar plate;
  - the hotbar jellies from the middle out, each followed by its bubbles, icon, title and badge;
  - SPAWN at +0.46 s;
  - the coin bars at +0.56 s;
  - the list at +0.62 s;
  - the gear at +0.8 s;
  - SPAWN's shine starts at +1.6 s.
- **Back from a menu** (Shop, Loadout): a quick pop, 0.26 s with a 0.04–0.1 s stagger, no droplets, so menus feel
  instant. Today's lobby replays its full entrance here.
- **SPAWN:** the press, a lime burst, the title turns SPAWNING..., and the key hint sinks.
  - At +0.28 s the HUD dries away: the hotbar at +0.1 s (edges first), the sides at +0.16 s, SPAWN at +0.32 s.
  - Then today's deploy splatter.
- **Map vote:**
  - Gamemodes hops into "Vote", and its badge shows the seconds left, stamping each one (like the match countdown).
  - Its jelly breathes, the second thing on screen that moves.
  - Gamepad selection starts on it, as today.
- **Reduced motion** (GuiService.ReducedMotionEnabled, through UiFx.IsReducedMotion): parts fade in and out. There is
  no idle motion, no droplets, no shine and no wobble. Colours, the yellow title and the key hint stay.

---

## 3. Built only from current frames

| Part (`Drafts.LobbyHUDScreen.Screen.…`) | Plan |
|---|---|
| SpawnBtn (Blob: Bubble1–6, Body, Rim, Swirls, Shine; Title) | kept; R1, R2, R3, motion |
| Hotbar (Plate; Categories: LoadoutBtn, InventoryBtn, ShopBtn, GamemodesBtn, PassBtn, each Blob{Bubble1–4, Body, Rim, Swirls}, Icon, Title, Badge{Dot, Count}) | kept; R3, R9, vote state, motion |
| Currency (Gems, Coins: Bar{Outline}, Counter, Icon, AddBtn{Shine, Icon, Outline}) | kept; R3, motion |
| Players (Heading{Plate, Title, Trophy}, Row1–6{Plate, PlayerName, Score}) | kept; Row1 becomes the row template; R4, R8, motion |
| **New, native, no art** | `SpawnBtn.Keycap` (frames + text, the match HUD's keycap look), `Scrim` (UIGradient frame), your row's outline (a UIStroke on its Plate) |
| **Art reused for effects** | InkSplatterScreen Splat1–5 (bursts, tinted), the kit's droplets, UiFx.Shine with a white silhouette of the SPAWN body (today's SpawnShine), the live LobbySettingsBtn |

---

## 4. Build plan (if you OK the look)

| Step | What | Done when |
|---|---|---|
| L0 | Pull each script below at its checksum. Line up with the sessions that work in the lobby (walkable plate: LobbyController.LobbyWalk; titles; skin crates: CrateController; quests: the coin eruption and QuestToast). | sources match the local copies |
| L1 | **Template**: on `Drafts.LobbyHUDScreen`, add `SpawnBtn.Keycap`, `Scrim`, the row outline (off by default), a `GearSpot` frame for the runtime gear, and `Row1` as the row template (Row2–6 kept for the design view, hidden at runtime). Built by `build_l1.lua`, which refuses to overwrite. | 11 screen sizes: nothing off-screen, no new overlaps; **your OK on Edit captures** |
| L2 | **Binder**: `LobbyController.Screens.LobbyScreen` learns this layout (feature-detected by `Screen.Hotbar`, so today's Group 367 screen keeps working). Button map: Loadout → loadout screen, Shop → weapon shop, Inventory / Pass → coming soon, Gamemodes → coming soon or Vote, + buttons → coming soon. SPAWN is always pressable (SPAWN → SPAWNING...; today's "Next round..." prompt isn't used on this screen), coins (`SetCurrency`), gems 0, badges (D3), Players list. For the list, the server mirrors each player's `Stats.Wins` (D2) into a Player attribute. | Lobby specs updated and passing |
| L3 | **Motion**: a new `LobbyController.LobbyMotion` on InkSplat + UiFx (SPAWN's hover drip builds on UiFx's Ooze drip loop from today's lobby plates, plus the death screen's let-go droplet; the stretch keeps AnchorPoint 0.5 by moving the drop down half its extra height): opening / back / deploy orchestration, idle (SPAWN breathing, bubbles, shine; badge and + nudges), hover / select / press looks, events (coins, badges, rows, vote). One UIScale per part (it adopts UiFx's `UiFxScale` where there is one). Droplets pooled. One Heartbeat loop, paused while the screen is hidden. | new `Lobby/LobbyMotion.spec`: curves at fixed times, reduced motion = fades, droplet budget, nothing moves at rest but SPAWN |
| L4 | Gamepad and touch: selection links (hotbar row, SPAWN above it, the + column on the left, the gear), F / X / tap hints, the phone list (R8), touch hit sizes. | Device previews |
| L5 | Full suite with Studio drawing. | 0 failed |
| L6 | Lobby playtest: a frame log and captures. Then you decide. **The swap:** today's `LobbyScreen` goes to `Drafts.LobbyScreen_Group367`, and `Drafts.LobbyHUDScreen` becomes `StarterGui.UI.LobbyScreen`, so Keys / ScreenPolicy / UiScreens stay valid. | your OK |

**Scripts touched:**

| Script | Change |
|---|---|
| `LobbyController.Screens.LobbyScreen` | the LobyHUD layout (L2) and hooks for LobbyMotion |
| `LobbyController` | coins / profile / vote already flow through the binder. **Its top level is at 199 of Luau's 200 locals**: anything new goes in submodules. |
| `LobbyController.LobbyMotion` | new |
| Server: DataService (or ProgressionService) | sets a `Wins` Player attribute on load and on change (D2) |
| Template | L1 additions, then the L6 swap |
| Specs | LobbyScreens, LobbyLayout, UiScreens (the authored-lobby contract becomes: hotbar buttons, SpawnBtn, Currency rows), LobbySpawnShine (the shine moves to SpawnBtn.Blob.Body), LobbyDrips (this design has no drips), new LobbyMotion |

**Rollback:** the swap is reversible. Put `Drafts.LobbyScreen_Group367` back as `LobbyScreen`; the binder feature-detects
the layout, so the old screen works unchanged.

---

## 5. Decisions (my recommendation in bold)

| # | Question | Options |
|---|---|---|
| D1 | Scope | **motion + readability on your LobyHUD design, then make it the live lobby after your OK** / motion only, no readability changes |
| D2 | What the Players number counts | **wins (profile `Stats.Wins`; matches the trophy)** / level / splats |
| D3 | Which buttons show badges | **only real counts (Loadout: new unlocks not seen yet; Shop: new bundles); none on coming-soon buttons; hidden at 0** / always show the numbers |
| D4 | SPAWN key hint | **keycap sticker: F / X, none on touch** / no hint |
| D5 | Hover and gamepad look | **lift + ×1.1 + yellow title + wobble + shine** / UiFx default (×1.04 and the selection ring) |
| D6 | Bottom fade | **on, light (32 % at the edge)** / off |
| D7 | Motion at rest | **SPAWN only, plus rare badge / + nudges** / every jelly's bubbles bob too / nothing moves |
| D8 | Opening | **full ink-splat opening when you arrive and after a match; a quick pop back from menus** / full every time / quick every time |
| D9 | Speed | **entrances and events at 1/4 speed, hover and press at full speed (as in matches)** / everything at 1/4 |
| D10 | Settings gear | **just left of the Players list, ×0.8** / bottom-right (the touch jump button sits there while walking the lobby plate) / inside the Players heading |
| D11 | Phones | **list ×1.45, top 3 + you, under the top bar** / proportional, as today / hide the list on phones |
| D12 | Gems (the game has none yet) | **show 0 and "coming soon" on its + (today's lobby)** / hide the Gems row until gems exist |
| D13 | Map vote | **Gamemodes becomes Vote, its badge counts the seconds, its jelly breathes, the selection starts on it** / today's VOTE behaviour only (title + hop) |

---

## 6. Risks
- **Shared scripts.** Several sessions work in the lobby today (walkable plate, titles, skin crates, quests). Re-pull
  every script and check its checksum before each push. LobbyController is at its local limit.
- **Touch controls while walking.** On touch, the lobby plate's thumbstick (bottom-left) and jump button (bottom-right)
  share the screen with the coin bars and the hotbar's ends. The coin bars and + buttons still take taps first (GUI
  over the thumbstick), and nothing of this design sits under the jump button (R7 keeps the gear away from it). Check
  on a device in L4.
- **Fades undo transparency** (UiScreens transitions). New parts get their resting transparency when they're built,
  never mid-fade.
- **One UIScale per part.** LobbyMotion adopts UiFx's scale on buttons instead of adding a second one.
- **Frame time.** Droplets are pooled frames (at most 30 alive; none on Low graphics). No CanvasGroups. The shines are
  single gradients on copies, as UiFx.Shine does today.
- **Timing specs need Studio drawing.** Use the NumberValue probe; the lobby tween specs already flake when Studio is
  in the background.

---

## Tools (reusable)
- `tools/plan2json.py`: an import's `plan.lua` → `preview/src/parts.js` (absolute boxes, styles, pictures). Any
  figma_import screen can be previewed this way.
- `preview/src/engine.js`: the InkSplat port and drawing helpers (from `../hud_redesign`).
  `lobby.js`: the generic part renderer (Frames, UIStroke / UIGradient / UIShadow, images, Shadow+Text labels) and the
  plan's poses. `scenes.js`: timed events. `main.js`: frame, cursor, captions, phone layout, stills.
- `tools/record.mjs`: headless Chrome over the DevTools protocol (`stills`, `frame`, `video`); stills can carry a
  phone `device`. `tools/mp4`: frames → H.264 (no ffmpeg on this Mac). `tools/render_all.sh`: every scene → MP4.
