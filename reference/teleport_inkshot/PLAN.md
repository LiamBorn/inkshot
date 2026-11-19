# Teleporting (InkShot): plan (2026-10-16)

> **Update, 16 Oct:** the user removed the teammate card ("Remove this frame to the right"). The Weapons frame stays
> hidden as today; A4, M10, D8 and the card parts of C3 / §8 are dropped, D7 = removed, slime is in four places. Videos
> re-rendered without it.

> "Create me a detailed Plan including videos for Settings look within Figma under Splatoon UI and under the page InkShot
> and the frame would be labeled as "Teleporting". Teleporting will be for whenever a user wants to assist to help out
> another player. Include these things 1. Animate, Tween, and add effects to this Equipping Frame (Include slime effects
> where its needed) 2. Add a map moving effect depending on where a user moves his curser thats where the map will go (See
> Video Reference) 3. I created some frames of what will be included within the map, add on to it if needed."

- "Settings look" and "Equipping Frame" are read as **this frame**. Both phrases were carried over from earlier
  requests, as in the GameplayHUDNew plan.
- "Assist / help out another player" is the **Super Jump map**: today's StageMapScreen, which you open with M to jump
  to a teammate.

**Status: BUILT + LIVE in WIP (Studio) on 2026-10-16, all ★ picks.** Record: `build/CHANGES.md`. Rollback: `build/rollback.lua`.

Originally a plan, six preview videos and an interactive preview.
- Your Figma file was only read. This time no temporary page was needed, so nothing was created or deleted.
- Studio was offline, so the code facts come from the 10-11 to 10-15 mirrors (`code_map/MAP.md`).

**Published plan (private artifact, page + videos + live preview):** https://claude.ai/artifact/1HxRhGgRdP2fyJ5o1Bj3xS

**Where things are** (`reference/teleport_inkshot/`)
- `PLAN.md` (this file).
- `code_map/MAP.md`: the live code map, with file:line refs.
- `figma/`:
  - `teleporting_inkshot.png`: the frame export;
  - `bg_raw*.png`: the frame's background picture;
  - `slime_frame.png`: your Lime Slime Frame, transparent;
  - `user_screenshot.webp`: your screenshot.
- `reference/map_ref.mov`: your clip. `ref_video/` holds frames and contact sheets from it.
- `preview/`:
  - `src/tp.js`: three.js stage + the Figma layers + the demos;
  - `src/kit.js`: motion curves;
  - `stage.css`, `art/` (`stage_tidewater.json` = the real Tidewater blocks, `slime_us.png` = your slime frame in
    team ink, the guns and the avatars);
  - built by `build.py`.
- `videos/tp_{open,cursor,pick,states,devices,looks}.mp4`.
- `tools/`:
  - `record.mjs`: headless Chrome on port **9905**;
  - `render_videos.sh`;
  - `mp4`: AVFoundation, since there is no ffmpeg;
  - `dump_stage.mjs` + `register.mjs` / `three_hook.mjs`: they dump an INKWAVE stage into the preview.

---

## 1. What I looked at

### Your frame: `Teleporting` (group `994:3551`, 1920×1080, InkShot page at (-2329, 4566))

| Layer | Figma values | Notes |
|---|---|---|
| `Background` | the baseplate shot, 50 px corners, 10 px `#bfbfbf` inner stroke | presentation only (not imported) |
| `Title` "Test Map" | Fredoka Bold 100, white, 7 px outside stroke `#0a0712`, drop shadow 0/2 `#0a0712`, **rotated 7.54°**, box 528×163 at (12, 81) | the map name |
| `Title` "Description" | Fredoka Bold 75, `#eeeeee`, 496×82 at (12, 203) | the mode name, or your respawn line |
| `Well` + "X" (`995:3604`) | 100×100 at (1718, 103), gradient `#0b0816`→`#191430`, 3 px outside `#0a0712`; "X" Fredoka Bold 75, white, 4 px black stroke | **new**: a close button |
| `Group 381` (marker) | 160×213 at (1520, 380): "Username" 35 px (white, 2 px black); `Keycap` 50×50 r10 white→`#dedaf0`, 3 px `#0a0712`, 0/3 `#5d567e` shadow, "1" 35 px `#1c1733`; `Well` 100×100 with the person glyph; stem 4×50 `#d9d9d9` | same size and well height (97 px above the foot) as today's `Marker1`, so MapView takes it unchanged |
| `Version` (`995:3602`) | "v12544 (BETA) • United States • 31ms", Fredoka Bold 20, black 38 %, centred, y 1015 | **new** here |
| `Weapons` (`994:3553`) | empty 300×400 frame at (1596, 577) | same spot and size as today's hidden `Weapons` area |

Compared with the live Teleporting design (`493:875`):
- **gone:** the `SuperJumpBar` key bar and Markers 2 and 3;
- **new:** the X well and the version line.

Also on InkShot: your **Lime Slime Frame** (`987:186`), the stretchable, colour-variable goo border. It is proposed as
the frame for the Weapons card.

### Your clip (Splatoon 3, 3.8 s, copied to `reference/map_ref.mov`)
- The stage is a tilted 3D model floating over the blurred match.
- Teammate cards sit at the screen edges with dotted leader lines; the cursor is a small ring with a short streak.
- **Measured** (cursor ring vs the cyan spawn corner over 16 frames): when the cursor moves 40 % of the screen width
  to the left, the stage turns toward it and drifts about **3.5 % of the width the other way**.
  - So the spot you point at comes toward the middle. It is a camera that *looks toward* the cursor, not a map that
    slides along with it.
  - The follow is smooth, with roughly 0.3 s of lag.

### The live game (`code_map/MAP.md`)
- **Open / close:** the Map is a **Hold** on M (Tab has been the leaderboard since 10-10) and View on gamepad. On touch
  you tap the minimap card. Esc opens the Roblox menu.
- **Screens:** StageMapScreen is DisplayOrder 23 and frees the cursor. The pins live in MapController's code-built
  `InkTacticalMap` (DisplayOrder 20), *under* the screen.
- **Camera:** it overrides the real camera: a 63° pitch, 30° FOV, crane 0.42 s up / 0.34 s down.
  - The lean is ±5.2° yaw and ±2.9° pitch, damped at 4/s. There is no pan, no zoom and no lean on touch.
- **Pins:**
  - every teammate (players and bots), keys 1-9, Base 0;
  - clones of `Marker1` at 0.8 size, with headshots;
  - snapped within 72 px;
  - an 18-dot arc;
  - splatted countdown, "↑" while jumping, "ON RESPAWN" plans.
- **Super Jump:** `RequestSuperJump`, then a **0.75 s vulnerable charge** and a flight of 1.15 + min(0.6, d/320) s.
  No cooldown, no cancel.
- **Looks:** no blur or depth of field, only the dark TiltTop / TiltBottom edge bands.
  - The ink is EditableImage textures on the real faces.
  - TurfRaster notes that EditableImage is **not accessible in this place**, so the 2D map falls back to Frames.
- **Version line:** `LoadoutModel.version` (InkShot Loadout).
- **Maps:** Tidewater Plaza and Test Arena are 5 v 5, Testing Map is 10 v 10. The rotation modes are Team Deathmatch
  and Capture the Flag.

---

## 2. The Build copy (your frame stays as it is)

| # | Change | Why |
|---|---|---|
| C1 | Group 381 → `Marker1`, a direct child of `Screen`. The person glyph stays as the fallback picture. | MapView clones `Marker1`; headshots fill the well |
| C2 | The X well → `Close` (button, 120 px hit area) + `Badge`: a Keycap copy at 0.62 on its lower right, showing M / VIEW / nothing on touch | it closes; the badge shows the key |
| C3 | `Weapons` → `Card`: your Lime Slime Frame (team-ink colour variable) around the 300×400 content (layout in §5 A4) | the hovered teammate's loadout |
| C4 | `Version` bound to `LoadoutModel.version`, refreshed every second while the map is open | the same line as the Loadout screen |
| C5 | No `SuperJumpBar`: the keys live on the markers and the X badge | your design |
| C6 | Background hidden (presentation only) | |

---

## 3. Ask 1: motion, tweens and effects

All of these are in the videos. "Slime" marks the five places where goo is used. Each can be cut on its own (D10).

| # | Moment | What happens | Timing |
|---|---|---|---|
| M1 | **Open** (tap M) | The crane rises as today (0.42 s), then overshoots about 3° and settles (outBack 1.15). In the mockup the stage swings in from the side to stand in for the real crane, which starts at your gameplay camera. | 0.42 s + 0.25 s settle |
| M2 | Frame | Look A: the edge bands and a soft vignette fade in. Look B: the match blurs to 16 px. | 0.45 s |
| M3 | Title | A stamp: 1.6× → 0.96 → 1, with the tilt settling on 7.54° | +0.12 s, 0.54 s |
| M4 | Description | Slides up 16 px and fades in | +0.30 s, 0.28 s |
| M5 | X well | Pops 0 → 1.15 → 1 | +0.24 s |
| M6 | **Markers drop** (slime) | Each falls 150 px onto its teammate (0.22 s, gravity), squashes 0.7 → 1 (spring), the stem draws down, the key cap pops, the name fades in. A small team-ink splat lands under the foot and dries into the ground dot (white for Base). | from +0.34 s, 0.06 s apart |
| M7 | YOU arrow | Pops in | +0.30 s |
| M8 | Idle | Markers bob ±3 px (2.2 rad/s, each its own phase). YOU stays still. | always |
| M9 | **Hover a marker** | Well ×1.13 with a team-ink ring; key cap lifts 7 px and the name 5 px; a ground ring pulses. The ink arc draws from you in 0.22 s and its white dots march; a landing ring pulses at the target. The cursor ring locks onto the well (dashed, turning). | in 0.1 s / out 0.14 s |
| M10 | **Card** (slime) | First hover: a jelly pop (X 0.3 → 1, Y 1.55 → 1, spring k 260 c 13, slides in 70 px). Three ooze drips hang from its bottom edge; one lets a drop go every 1.9 s. Another teammate: squash 0.93 → 1.06 → 1 and a 0.12 s content cross-fade, no second pop. No hover for 0.55 s: it squashes away in 0.2 s. | |
| M11 | **X hover** (slime) | Ink rim 3 → 9 px, −8° tilt, ×1.08, two ooze drips grow under the well. Press: squash 0.93 → 1.06 → 1; it closes 0.12 s later. | |
| M12 | **Pick** (slime) | The well floods with team ink **over the 0.75 s charge**: the wavy liquid you kept on the abilities, so it doubles as the charge meter. Other markers fade to 45 %, the arc thickens, five ink blobs run along it. At launch the overhead eases out (0.32 s) into the flight. | 0.75 s + 0.32 s |
| M13 | Refused pick | Shake (10 px, sin 62t, 0.34 s); the key cap flashes red; "Respawning in N" rises above the marker | 1.3 s toast |
| M14 | Teammate respawns (slime) | Punch 1.2× and a small ink burst under the marker | 0.3 s |
| M15 | In combat | Red pulse ring around the well (1.4 Hz), red arc and landing ring, red chip on the card | while true |
| M16 | **Close** (X / M / VIEW) | Markers pop off (×1.25, then 0, 0.03 s apart); title and description lift and fade (0.22 s); the card squashes away; the camera drops back | 0.4 s (0.32 s after a pick) |

Today the markers only grow in (0.6 → 1), hover is ×1.12, a refusal shakes 5 px, and a pick pops 20 %. All of it is
per-frame maths in MapView with no TweenService. The new motion stays per-frame maths, so it keeps working at any
frame rate and under the death screen.

---

## 4. Ask 2: the map follows your cursor

**★ A, Look-to** (the clip). With x, y = the cursor's offset from the screen centre (−1 … 1):

| Value | Today | ★ A Look-to | B Follow |
|---|---|---|---|
| Orbit (yaw) | ±5.2° | **−11° · x** | +8° · x |
| Tilt (pitch) | ±2.9° | **−5° · y** | +5° · y |
| Look point | fixed | **slides 17 % toward the ground point under the cursor** | slides 12 % with the cursor |
| Distance | fixed | **−4 % toward the edges** | fixed |
| Smoothing | exponential, 4/s | **spring k 42, c 12** (about 0.35 s, a hint of overshoot) | same spring |

- **Mouse:** the real pointer drives it. Today the OS arrow shows with a ring on it; ★ D6 hides the arrow while the map
  is open and draws the clip's ring with a short ink streak.
- **Gamepad:** the virtual cursor (0.75 screens/s, starting at (0.5, 0.62)) drives the same look.
- **Touch** (new; today there's no lean on touch): drag anywhere on the stage to swing it, the look follows your
  finger, and it springs back to the middle when you let go. Tap a marker to jump.
- **Guards:**
  - the look freezes during a pick's charge and the flight hand-over;
  - picks still need the map 70 % open, and the 72 px snap is unchanged;
  - with the ★ numbers the stage moves at most about 70 px and turns 11°, so it never leaves the screen;
  - the fit's right limit moves to x = 0.62 so the stage never runs under the card (§11).
- **Code:** MapCamera only.
  - The three lean constants (`CAM:34-37`) become a `MapCamera.Look` table: Style, Yaw, Pitch, Pan, Zoom, Spring K/C.
  - `leanTarget` gains the pan and zoom.
  - The 4/s damping becomes the spring.
  - The pins already project through the rendered camera, so they follow for free.
  - `Look.Style = "Lean"` brings back today's numbers.

---

## 5. Ask 3: what's on the map (your frames, plus additions)

Your frames:
- **title** (map name);
- **description** (mode or respawn line);
- **X** (close);
- **marker** (each teammate);
- **version line**;
- **Weapons** (now the card).

| # | Addition | Source |
|---|---|---|
| A1 | **Base** marker (key 0 / d-pad ↓): home icon, white ground dot, always safe | live |
| A2 | **YOU** arrow (facing). Its label hides under a pin. | live |
| A3 | **Jump arc + landing ring**: today's 18-dot arc restyled as an ink line with marching white dots | live, restyled |
| A4 | **Teammate card** in the Weapons frame (300×400, Lime Slime Frame in team ink): avatar well 78; name 30; status chip SAFE / IN COMBAT / SPLATTED; K / D; HP bar (green → yellow → red); LOADOUT, 3 rows of WeaponIcon "Sketch" + name + slot; footer key cap + "Super Jump" (pad: d-pad glyph or "A · Super Jump", touch: "Tap to Super Jump"). Base gets a short card. | Store already has Weapons[1..3], HP, Alive, RespawnAt, K/D/A, AvatarUserId |
| A5 | **States**: splatted (grey well, countdown, refused + toast), mid-jump "↑" (live), **in combat** (red pulse, new), ON RESPAWN plan (live) | |
| A6 | **Key caps per device** on the markers: 1-9 / 0; d-pad ← ↑ → ↓ for 1-3 + Base (pins 4+ have none on pad); none on touch | live |
| A7 | **X badge**: M / VIEW / none | new |
| A8 | **Ring cursor + streak**, locking onto the hovered well | restyle of the live ring |
| A9 | The frame: A = edge bands + vignette, B = blurred match (D1) | |

Not added:
- enemy markers (never shown, a live rule);
- the clip's edge cards with leader lines: one card keeps the screen clean (D7 B lists all teammates instead);
- a turf %: TDM and CTF don't score turf.

---

## 6. The two looks (D1)

- **★ A, the real stage** (what MapController does today: the real camera craned overhead).
  - You get the real ink on the real faces, the real teammates moving, and the 3D landing columns.
  - The match can't be blurred behind it, because the stage *is* the match.
  - Roblox has no GUI backdrop blur. Depth of field can't focus 490 studs away (FocusDistance stops at 200).
  - So the edge bands (live) and a vignette frame it.
  - Cheapest, and already verified.
- **B, a floating miniature** (the clip): a white copy of the stage over the blurred match.
  - **Build:**
    - at map load, copy the map's static parts (anchored, no props / paint / players) into a ViewportFrame's
      WorldModel on StageMapScreen, behind the UI, white SmoothPlastic;
    - a Lighting BlurEffect (16) on the real view while open;
    - the ViewportFrame camera uses the same fit and Look-to;
    - pins project through it.
  - **Costs:**
    - the stage renders a second time while open (check phones);
    - **no ink** unless the place allows EditableImage (blocked today); fine for TDM and CTF, which don't score turf;
    - the 3D landing columns don't show on the copy (the GUI landing ring does);
    - teammates show only as pins.

---

## 7. Opening and closing (D2)

- **★ Tap M (or View) opens it and it stays.**
  - Hold for more than 0.3 s to peek: letting go closes it, as today.
  - Tap again, the X, or View closes it.
  - Taking damage while alive closes it (D16), because Fire is off in the Map context.
- **Code:**
  - The `Map` action becomes a ToggleOn latch (InputController already has these); MapController closes a held peek on
    release.
  - The X calls `InputController:Unlatch("Map")`; on touch it calls `SetVirtualAction("Map", false)`.
  - Opening the Roblox menu clears the latch.
- Esc is not usable: it is the Roblox menu.
- **Specs:** CrossPlatform Coverage / Glyphs, InputCamera.InputProcessor and InspectGate (the Map rows).

---

## 8. Wiring and what moves

| Where | Change |
|---|---|
| `StarterGui.UI.StageMapScreen` | The InkShot template (Build copy import). It keeps `MapName`, `Description`, `Marker1` (direct child) and `Weapons`→`Card`, and adds `Close` + `Badge` and `Version`. No `SuperJumpBar`. The current one goes to `Drafts.StageMapScreen_Teleporting`. |
| `MatchHud.Screens.StageMapScreen` | Third design path "TeleportingInkShot" (has `Screen.Close`, no `SuperJumpBar`): title/description fit, version line, X + badge per device, the card from the hovered pin (Store order matched to MapController's combatant-id order), card motion (M10). The bar code stays for the other designs. |
| `MapController` | Latch + peek (§7). A public `Close()` for the X. `GetHovered()` for the card. The look freezes during the charge. Close on damage. Fit right limit 0.62. |
| `MapController.MapView` | Marker drop, squash, bob and ground splat (M6/M8), hover (M9), refusal (M13), respawn burst (M14), in-combat pulse (M15), close pop (M16). Well liquid over the charge (M12). Ring cursor + streak (A8). Arc restyle (A3). |
| `MapController.MapCamera` | `Look` table + pan / zoom + spring (§4), crane settle (M1), pitch 55° (D5) |
| `Controllers.InputController` + `Shared.Config.InputConfig` | `Map` as a latch with peek-on-hold |
| Server: combat timer → Store | **InCombat** per combatant (damage dealt or taken in the last 4 s; to verify: reuse the timer behind the Lobby button's 5 s InCombat lock), replicated as an attribute. No new remote. |
| Specs | HudScreens "StageMapScreen" (new design tests; the old tests run on the Draft); MapDiorama (look, crane, markers); input specs. `UiScreens` stays at **21**. OpenWipe stays off for this screen. |

Rollback:
- swap the templates back (the binder and MapController feature-detect the design);
- `MapCamera.Look.Style = "Lean"`;
- `InputConfig` Map `Kind = "Hold"`.

---

## 9. Decisions (★ = recommended; the videos show ★)

| # | Question | ★ Recommended | Other choices |
|---|---|---|---|
| D1 | The look | **A: the real stage**, edge bands + vignette | B: floating miniature over the blurred match (the clip) |
| D2 | Opening | **Tap toggles, hold peeks** | B: hold only (the X then only matters on touch); C: toggle only |
| D3 | Cursor motion | **A: Look-to** (the clip) | B: Follow; C: today's lean |
| D4 | Strength | **11° turn, 17 % slide, 4 % zoom** | B: half; C: double |
| D5 | Pitch | **55°** (the walls read, like the clip) | B: keep 63° |
| D6 | Cursor | **Hide the OS arrow; ring + streak** | B: keep the arrow + ring (today) |
| D7 | Weapons frame | **The hovered teammate's card** | B: a list of every teammate's loadout (the clip's panel); C: leave it empty |
| D8 | Card frame | **Your Lime Slime Frame in team ink** | B: a plain dark card |
| D9 | In combat | **Show it** (new Store field) | B: skip |
| D10 | Slime | **The five places** (M6, M10, M11, M12, M14) | B: card only; C: none |
| D11 | Marker idle bob | **±3 px** | B: none |
| D12 | Pick feedback | **The well floods over the charge** | B: today's pop |
| D13 | Touch | **Drag to swing, springs back** | B: no lean on touch (today) |
| D14 | Version line | **Show it** | B: hide it in matches |
| D15 | Key hints without the bar | **Caps on the markers + X badge** | B: a slim hint line above the version on your first 3 opens |
| D16 | Damage with the map open | **Close it** (you can't fire in the Map context) | B: keep it open |

---

## 10. Build steps (after you approve)

| Step | What |
|---|---|
| M0 | Re-check `code_map/MAP.md` against live Studio (it was offline today) |
| M1 | Figma **Build copy** of `994:3551` (yours untouched): C1-C6, the card from the Lime Slime Frame |
| M2 | Import with **figma-roblox-ui-import** → `StarterGui.UI.Drafts.TeleportingInkShot`, checked at 11 screen sizes |
| M3 | Go live with **roblox-ui-go-live**, four parallel sessions: (a) MapCamera + input latch, (b) MapView motion + cursor, (c) binder + card + version + X, (d) server InCombat → Store |
| M4 | Specs + full suite; Studio previews (UIController DevBridge Scene "Map"; MapController DevBridge Open / Hover / Select) |
| M5 | Swap the templates, then a live playtest on Tidewater 5 v 5 with bots: open / peek / X on each device, look-to, card, pick → charge → flight, splatted plan, in combat |
| M6 | `CHANGES.md` + `rollback.lua` |

---

## 11. Risks

- **The card over the pins:** the card covers x 1596-1896. The fit's right limit at 0.62 keeps the stage clear.
  PinSpread already keeps the markers on screen.
- **Toggle muscle memory:** hold-to-peek keeps today's habit, and D16 closes the map when you're shot.
- **Long map names:** the title fit (TITLE_MAX 660 design px) scales "Tidewater Plaza" at 100 px, as today.
- **Look B,** if picked: the double render on phones, and no ink unless EditableImage is allowed.
- **InCombat:** the server timer's name and place must be verified (Studio was offline).
- **Mockup vs game:**
  - the stage is INKWAVE's Tidewater blocks, not the Roblox meshes and props;
  - the ink is painted for the mockup;
  - the sea stands in for the real surroundings;
  - the avatars and gun icons come from the GameplayHUDNew preview.

---

## 12. The videos (`videos/`, 1920×1080, 30 fps)

| File | Length | What it shows |
|---|---|---|
| `tp_open.mp4` | 9 s | Tap M → stage swings up, title stamp, X pop, markers drop with ink splats; idle; X hover drips; click X → close; hold M to peek |
| `tp_cursor.mp4` | 12.5 s | ★ A Look-to around the corners and in circles, then B Follow, then C today's lean |
| `tp_pick.mp4` | 10.6 s | Hover → card splats in, arc draws; card swaps; an in-combat teammate; click → the well floods over the 0.75 s charge → hand-over to the flight |
| `tp_states.mp4` | 12.4 s | Splatted teammate (refused, toast, respawn burst); Base; you splatted → plan with ON RESPAWN |
| `tp_devices.mp4` | 11.6 s | Gamepad (stick cursor, d-pad caps, pin 4 has none, VIEW badge) and touch (drag to swing, tap to jump) |
| `tp_looks.mp4` | 11 s | ★ Look A (real stage, bands) next to Look B (floating miniature over the blurred match) |
