# InkShot Settings: your 4 Figma frames as the in-game Settings panel (plan, 2026-10-15)

**Request (user, 2026-10-15, with 4 screenshots):** a detailed plan, with videos, for the Settings look in Figma
(Splatoon UI → page **InkShot** → groups **InkShotSettings1, 2, 3 and 4**). Players use it to change their settings
during a match and in the lobby.
1. Animate, tween and add effects to the frame, with **no slime effects**. When someone opens Settings it should drop
   down like a list, showing all the information. (Your message said "this Equipping Frame"; that reads as a copy
   from the equip request, so this plan treats it as the Settings frame, as the admin and GameplayNew plans did.)
2. Make sure every button works.

**Status:** BUILT + LIVE in WIP (2026-10-15), all ★ decisions: record `build/coordinator/CHANGES.md` (+ `build/zoom/`,
`build/audio/`, `build/crosshair/`, `build/rebind/` CHANGES.md). At planning time: plan + preview + videos only. Nothing was built. The Figma file was only read (no edits). The WIP place was
not opened: Studio wasn't connected, so `code_map/MAP.md` is built from the newest local mirrors (2026-10-13/14) and
every line number is re-checked live before any edit.

**Where things are** (`reference/settings_inkshot/`)
- Private artifact (page + live preview + the 4 MP4s): https://claude.ai/artifact/8CsCShegnCVkhGCvvNzQem
- `PLAN.md`: this file.
- `figma/`: Figma's renders of the 4 groups (`settings{1..4}_*.png`), your screenshots (`1-4.webp`), the page's layer
  dump (`inkshot_meta.xml`), and `assets/` (tab icons as SVG, the crosshair preview scene, the background).
- `code_map/MAP.md`: read-only map of the live settings, input, audio and crosshair code (paths, line numbers, specs).
- `preview/`: the interactive preview (`src/settings.js`, `stage.css`); `python3 preview/build.py` writes the page.
- `videos/settings_{general,crosshair,controls,match}.mp4`: 1920×1080, 30 fps. `tools/render_videos.sh` re-renders.
- `tools/record.mjs`: headless Chrome on port **9391** (refuses a port that already answers); `tools/mp4`: frames →
  H.264 (AVFoundation, no ffmpeg here).

---

## 1. Summary

- **Your 4 frames become the Settings panel** that K, the lobby gear, the HUD "Settings [K]" key, the touch SETTINGS
  button and gamepad Start already open, in the lobby and in a match. It replaces today's Settings screen (Figma
  577:146) in place: same screen name, same layer (DisplayOrder 57, frees the cursor), same open routes, so nothing
  else in the game moves. The old screen stays parked in Drafts as the rollback.
- **Opening is a list dropdown** (§6 M1): the tabs drop in one by one, then the list unrolls from the top, row after
  row (each row's slot grows from 0 to full height, 35 ms apart), the info panel slides in from the right and RESET ALL
  rises in. Closing folds the list back up from the bottom. No ink, no drips, no goo.
- **Every button works** (§5): the 4 tabs, the red X, every slider, every OFF / ON pair, every key box, RESET, RESET ALL
  and the scrollbar, by mouse, keyboard, gamepad and touch. A "no dead buttons" spec checks that every button in the
  template has a handler.
- **What is new under the hood** (most of your rows don't exist in the game yet):
  - GENERAL: Aiming Sensitivity, Aiming FOV Scale, Toggle Aim, and separate **Weapons** and **Movement** volumes.
  - CROSSHAIR: the whole tab. The settings restyle the real match crosshair, and the info panel shows a live copy of it.
  - CONTROLS: **key rebinding**, which the game has none of today (two keys per action, saved with your profile).
- **Your design is kept; a few things in it need a fix first** (§3): no selected-tab look is drawn, both OFF and ON are
  lit at once, some slider knobs cover their max number, the rows Drop / Interact and Aim = Q don't exist or clash with
  the game, a few credits names are misspelt, and 12 settings players have today are missing from the frames.

## 2. Your frames (page InkShot 863:146; each group 1920×1080)

| Group | Frame inside | At | What it holds |
|---|---|---|---|
| InkShotSettings1 `885:379` | Settings General `885:146` | (6220, 147) | GAMEPLAY: Camera Sensitivity, Aiming Sensitivity, Third Person Camera OFF/ON, Field of View 60–90, Aiming FOV Scale, Toggle Aim OFF/ON · AUDIO: Weapons, Movement, Music · info "THIRD PERSON CAMERA" |
| InkShotSettings2 `885:630` | Settings Crosshair `885:380` | (8240, 264), 1084 tall | SIZE: Dot Thickness 0–10, Bar Thickness 0–10, Bar Length 0–30 · COLOR: Red / Green / Blue 0–255 · STROKE: Enabled, Transparency 0–1 · info panel with a crosshair **Preview** scene, "BAR LENGTH" |
| InkShotSettings3 `886:371` | Settings Controls `886:146` | (10260, 147) | COMBAT: Shoot (LMB), Aim (RMB / Q), Reload R, Melee F, Inspect V, Drop B · MOVEMENT: Crouch / Slide (C / SHIFT) · EQUIPMENT (empty) · info "INTERACT" |
| InkShotSettings4 `886:539` | Settings Credits `886:372` | (12280, 147) | PRODUCTION, PROGRAMMING, 3D/2D ART with 7 name / role rows, list full width, no info panel |

Shared shell in every frame: Roblox top bar (mock, for spacing), 4 black tabs with icons (GENERAL gear, CROSSHAIR,
CONTROLS keyboard, CREDITS person), a red X, the scrolling list (black headers 764×62; rows 764×70, translucent grey
with a light lip; Controls rows 88 tall), the info panel 424×685 with a header, description and RESET, RESET ALL
under the list, and the version line. Text is **Fredoka Bold** (becomes FredokaOne in Roblox, as in every import so
far) with a 1.5 px dark outline and a 2 px drop shadow. Reds: `#e8202a → #b5101a → #7a0610`; ON green: radial
`#b6f5c6 → #58c874 → #2a9248`; OFF red: radial `#ff4040 → #d41616 → #9a0a0a`.

## 3. Fixes to draw in a Build copy first (C1–C12)

Your 4 groups stay untouched. M0 (§9) copies them into one **"InkShotSettings · Build"** frame and draws these.

| # | What | Why |
|---|---|---|
| C1 | **One shared layout.** Use frames 2–4's positions for everything: tabs at x 356, X at 1597, list at 357, info panel at 1148. | Frame 1 sits 41 px further right than the others; frame 2 is 1084 tall with its X outside the frame. In the game it is one screen, so the tabs can't jump when you switch. |
| C2 | **A selected-tab look** (D1). ★ a lighter face (`#4a4a4a → #161616`) plus a 4 px white underline that slides between tabs. | All 4 tabs are drawn the same, so you can't tell which tab you're on. |
| C3 | **An "unchosen" pill look**: the side that isn't picked turns grey (`#6d6d6d → #2b2b2b`), its label at 55 %. | Both OFF and ON are lit in every frame. |
| C4 | **Knob stays inside the track**: the knob's centre runs from half a knob in to half a knob from the end, and the Max number is always shown. | Aiming FOV Scale has no Max (the knob covers it) and Red / Green / Blue show "255:55" where the knob overlaps "255". |
| C5 | **Close button**: rename the X layer from "Reset All" to "Close"; its Gloss is 213 px wide inside a 50 px button. | The import names parts after layers, and code finds the X by name. |
| C6 | **Credits**: "@NightkillerYT" → "@NightKillerYT" (2 rows), "LiamBorn" → "@LiamBorn" (UI Designer, the 7th row, hidden below the fold); rename the row layers (still "@Jaaay64", "@MACDor"…) to their text; add a **LICENSES** section with the INKWAVE MIT notice (D12). | The licence notice must ship; today's Credits screen has it. |
| C7 | **Rows for the settings players already have** that the frames leave out (D3): Invert Camera Y, Toggle Squid, Camera Shake (GAMEPLAY); Master, Effects, Interface (AUDIO); a new **GRAPHICS** header with Quality (AUTO / LOW / MED / HIGH), Show FPS, Colour-Blind Inks; Aim Assist and the controller / touch sensitivity rows (shown only on that device). Plus one new component, the **4-pill choice row** (the toggle pills, 62 px wide). | Without them players would lose 12 settings that work today. |
| C8 | **CONTROLS rows that match the game** (D9, D10): COMBAT Shoot, Aim, Reload, Melee, **Grenade**, Inspect; MOVEMENT **Squid Form**, **Jump**, Crouch / Slide (C / **LCTRL**); EQUIPMENT Primary 1, Secondary 2, Utility 3, Special 4 / Q; a new **INTERFACE** header with Emote B, Map M, Score-Board TAB, Lobby L, Free Cursor ALT. Remove Drop and the Aim = Q spare. Add wide keycaps (SHIFT, SPACE, TAB, LCTRL, ALT), the **listening** box (white blinking ring, "•••", 5 s timer bar) and the **conflict** box (red flash). | There is no drop-weapon or interact action in the game; Q is the Special and SHIFT is squid, so those spares would clash (the input system errors on a clash at load). |
| C9 | **Info texts rewritten for this game** (every row has one; the preview has them all). | The Third Person text talks about Battle Royale and Ranked, and INTERACT about chests and dropped weapons, which aren't in this game. |
| C10 | **The game's real numbers** on the sliders (D2): Camera / Aiming Sensitivity 0.2–3 (1), Field of View 65–100 (82), volumes 0–100, crosshair defaults = today's crosshair (Dot 3, Bar 3, Length 8, white, outline on at 0.2). | Saved values and specs keep working; the crosshair doesn't change for anyone until they touch it. |
| C11 | **A States board** next to the Build frame: tab hover / selected, row hover (lighter face + white left bar), focused row (white outline), knob held, pill pressed, listening box, conflict box, RESET ALL → "SURE?", toast, info note. | The import reads states from hidden layers (the Equip v2 way). |
| C12 | **A phone version** (D16): list full width, the info panel as a sheet that slides up when you tap a row's name, tabs icon + short label. | 424 px of info panel doesn't fit next to the list on a phone. |

## 4. What the live game has today (details and line numbers in `code_map/MAP.md`)

- **Screen:** `StarterGui.UI.SettingsScreen` (the 577:146 import) with 5 tabs (Controls, Camera, Audio, Graphics,
  Accessibility), 4 row slots and one RESET. Path: every entry point → `UIController:OpenMenu("Settings")` → Menus
  (settings-only mode) → the `Settings` facade → `SettingsDesigner`, with the code-built `SettingsClassic` as fallback.
  Layer "Settings" DisplayOrder 57, modal, frees the cursor, Pop transition, the SPAWN splat wipe on open.
- **Data:** `SettingsConfig` has 17 fields (number / boolean / enum only). An edit is clamped, saved after 1 s through
  `RequestSaveSettings` (burst 3, 1/s), validated on the server and stored in `profile.Settings`; old profiles are
  repaired field by field, so new fields need no migration. There is a per-tab reset only.
- **Your rows vs the game:**

| Your row | Today |
|---|---|
| Camera Sensitivity | exists: `MouseSensitivity` 0.2–3 (pad and touch have their own) |
| Aiming Sensitivity | **new** (aim look speed is auto-matched to the zoom today) |
| Third Person Camera | exists as `CameraView`, but **first person is Studio-only** (your call on 2026-10-11) |
| Field of View 60–90 (70) | exists as `FieldOfView` in **horizontal** degrees 65–100, default 82 (≈ 52° vertical). Your 60–90 / 70 are vertical numbers: 70 vertical ≈ 102° horizontal, a much wider view than today |
| Aiming FOV Scale | **new** (each gun's zoom, −10° to −40°) |
| Toggle Aim | **new** (the mouse always holds; pad and touch already toggle) |
| Weapons / Movement volume | **new**: every sound shares one Effects channel today |
| Music | exists (0–1, default 0.6) |
| every CROSSHAIR row | **new**: the crosshair (6 per-gun styles in `CrosshairRig`) uses fixed config values |
| CONTROLS | **new**: no rebinding, the input config is frozen and errors if two actions share a key |
| CREDITS | exists as its own screen, with the INKWAVE MIT notice |

## 5. Every button, and what makes it work

### 5.1 The frame's own buttons

| Button | Mouse / touch | Keyboard | Gamepad | Does |
|---|---|---|---|---|
| GENERAL / CROSSHAIR / CONTROLS / CREDITS | click / tap | Q / E | LB / RB | switch tab (M2); the list rebuilds from that tab's rows; scroll back to the top |
| Red X | click / tap | Esc, K, Backspace | B, Start | close (M9); a pending save is flushed |
| RESET (info panel) | click / tap | R while a row is focused | X | puts the row shown in the info panel back to its default (glides, M7) |
| RESET ALL | click twice ("SURE?" for 2.5 s) | – | Y twice | resets every row of the shown tab (D11), wave + toast (M8) |
| Scrollbar / list | drag the bar, wheel, drag the list on touch | ↑ / ↓ moves the focus and scrolls to it | d-pad ↑ / ↓ | smooth scroll (M10) |
| Row (anywhere) | hover = info panel shows it; click = focus | ↑ / ↓ | d-pad | focus (white outline) |
| Slider | drag the knob, click the track (glides) | ← / → one step | ← / → (hold repeats) | sets the value live; saved 1 s after the last change |
| OFF / ON, choice pills | click / tap a pill | ← / →, Enter flips | ← / →, A flips | M5 |
| Key box | click | Enter on a focused row | A | listen for a key (M6) |

The binder is a new `Menus.Screens.SettingsInkShot` behind the existing facade, so K / gear / HUD key / touch /
Start and Back keep their routes, and the code-built panel stays as the last fallback (§9 M4).

### 5.2 GENERAL

| Row | Setting (new = ★) | Range (D2) | How it takes effect |
|---|---|---|---|
| Camera Sensitivity | `MouseSensitivity` (pad / touch rows show on their device) | 0.2–3, 1 | `InputProcessor` look speed (as today) |
| Aiming Sensitivity | ★ `AimSensitivity` | 0.2–3, 1 | multiplies the zoom look scale in `WeaponController.applyPresentation` (the FOV-matched speed stays the base) |
| Third Person Camera | `CameraView` (ON = Third) | – | as today; the row stays Studio-only unless D4 = B |
| Field of View (FOV) | `FieldOfView` | 65–100, 82 | `CameraController` (horizontal → vertical) |
| Aiming FOV Scale | ★ `AimFovScale` | 0–1, 1 | scales the gun's zoom kick before `SetFovKick("Weapon")` and passes the scaled kick to `GetZoomLookScale`; camera only, server accuracy unchanged |
| Toggle Aim | ★ `ToggleAim` | – | lets mouse presses latch Zoom in `InputProcessor.isLatchSource` (pad / touch already latch) |
| Invert Camera Y, Toggle Squid, Camera Shake | existing | – | as today |
| AUDIO Master, Effects, Music, Interface | existing (0–1 shown as 0–100) | – | the existing buses |
| AUDIO Weapons, Movement | ★ `WeaponsVolume`, `MovementVolume` | 0–100, 100 | two new SoundGroups under `InkAudio.Master`; weapon cues (`AudioConfig` shots, reloads, switches) and movement cues (steps, jumps, swims, squid) move to them; `AudioMath.busVolumes` gets the two buses |
| GRAPHICS Quality, Show FPS, Colour-Blind Inks | existing | – | as today |

### 5.3 CROSSHAIR

- ★ New fields `CrosshairDot` (0–10, 3), `CrosshairWidth` (0–10, 3), `CrosshairLength` (0–30, 8), `CrosshairR/G/B`
  (0–255, 255), `CrosshairOutline` (on), `CrosshairOutlineT` (0–1, 0.2).
- `CrosshairRig` reads them (D5): Dot → every style's dot, Bar Thickness → every line's width, Bar Length → the cross
  styles' bars (Rifle, Pistol), RGB → the base colour (the red "on target" and hostile tints still mix in), Outline →
  the navy back layer's transparency (off = hidden). The 6 per-gun shapes stay.
- **Live preview:** the info panel's preview box hosts a real `CrosshairRig.new(frame)` over the scene picture, so
  what you see is exactly what you get in a match. It pops (×1.25 → 1) on every change.
- Rollback: `CrosshairStyle = "Classic"` still restores the old crosshair.

### 5.4 CONTROLS: the key rebinding system (new)

- **What can be rebound (D9):** the 20 rows of C8, keyboard and mouse (LMB / RMB / MMB). Two boxes per action: a main
  key and a spare. WASD, Esc, K (Settings) and the map's Super Jump 1–9 stay fixed. On a controller the tab shows the
  pad layout read-only; on touch it explains the buttons (D7).
- **Picking a key:** click a box → it listens for 5 s (M6). While listening, the panel's own keys (Q / E tabs,
  Backspace, Enter, arrows; Menus binds them at CAS 3100) are sunk by a capture at CAS **3200**, so pressing Q binds Q
  instead of switching tabs. Esc cancels; Backspace clears the spare box (the main box can't be empty). Roblox's own
  keys (Esc, F9 console, F11, the Windows / ⌘ key) and K are refused with a red "RESERVED" note.
- **Clashes (D8 ★):** the key moves to the new action; the action that had it loses it (its box flashes red twice). If
  that leaves it with no key, its default comes back when it's free ("T moved from Reload · Reload is back on R"),
  otherwise its row shows "NO KEY" in red.
- **Storage:** a new profile field `KeyBinds` (action → main / spare KeyCode names, ≤ 2 each, ≤ 24 actions, names
  checked against `Enum.KeyCode` / mouse buttons on the server) and a new client→server remote
  `RequestSaveKeyBinds` (DataService, burst 3, 1/s; a RemoteFuzz template; the name has no result words). Profile
  schema v11 → v12 with an empty default; `SettingsConfig` stays flat, so its 17-key contract spec only grows by the
  new numeric fields.
- **At runtime:** `InputBindings` gets `Rebuild(overrides)` (the load-time clash check stays an error for the shipped
  defaults; overrides are checked softly), `InputController` unbinds and rebinds the `Inkwave.<Action>` CAS actions,
  and Tab / L / Left Alt (read directly today) switch to `InputBindings.KeysFor(...)`. `Glyphs`, `KeyHints`,
  `HudKeycaps` and the lobby key texts listen to a `BindsChanged` signal, so every "[R]" on screen updates at once.

### 5.5 CREDITS

Your rows with the C6 fixes, plus LICENSES (the INKWAVE MIT notice, word for word from today's Credits screen).
Rows highlight on hover; nothing else is clickable. The tab hides the info panel and RESET ALL and widens the list
(M2).

### 5.6 Gamepad and touch

- Gamepad: LB / RB tabs, d-pad moves the row focus (the focused row has the white outline), ← / → adjusts, A flips /
  listens, X resets the focused row, Y twice = RESET ALL, B closes. Start opens it (as today).
- Touch: tap tabs, rows and pills; drag knobs and the list; the info sheet slides up from a tap on a row's name (D16).

## 6. Motion and effects (all of them in the preview and videos; none use ink or slime)

Rule from the live code: the screen fades own transparency, so in the game the motion uses **Size, Position, UIScale,
Rotation and Color** only. The preview's row fades are clip reveals in the game (a row is revealed by its slot
growing).

| # | Moment | Motion (times from the preview) | In Roblox |
|---|---|---|---|
| M1 | **Open = list dropdown** | backdrop dims (0.25 s; lobby 22 %, match 38 % + world blur); tabs drop 26 px with a little overshoot, 0.05 s apart; the X pops in with a quarter spin (0.26 s); **rows unroll from the top: each slot grows 0 → full height in 0.2 s, 35 ms apart, content sliding down 10 px**; info panel slides in from +48 px (0.22 s); RESET pops (0.5 s); RESET ALL rises (0.42 s); version line fades in. About 0.7 s in all. | slots in a `UIListLayout` inside the ScrollingFrame, each a clipping Frame whose `Size.Y.Offset` tweens (Cubic Out); `UIScale` / `Rotation` / `Position` tweens for the rest; started from the OpenWipe's `OnReveal` (D14) |
| M2 | **Tab switch** | the pressed tab squashes to 0.94 and pops; the white underline slides to it (0.24 s); the old rows fade up 12 px (0.1 s), then the new rows unroll (25 ms apart); the info header text slides out up / in from below; to CREDITS the info panel slides out right and the list widens to 1217 px (0.3 s), back again on leaving | `Position` / `Size` tweens; two header labels in a clipping frame |
| M3 | **Row hover / focus** | face lightens, a white bar grows on the left edge, the label slides 6 px right (eased at 20/s); the info panel switches to that row; the focused row keeps a soft pulsing white outline | `MouseEnter` / `SelectionGained` on each row's hit button; face `Color` lerp; bar `Size.X` |
| M4 | **Slider** | grabbing scales the knob to 1.1; the fill and the number follow every step; release pops 1.1 → 1; a track click glides the knob there (0.14 s); a quiet tick per step | `UIScale`; drag through an invisible drag area (as today) |
| M5 | **OFF / ON and choice pills** | the picked pill squashes to 0.9 then pops to 1.08; its colour comes back over 0.16 s while the other goes grey; a white shine sweeps across it | gradient `Color` swap, `UIScale`, a clipped shine `Position` tween |
| M6 | **Key box** | listening: white ring blinking twice a second, "•••" counting, a timer bar shrinking over 5 s; a new key pops in (0.3 → 1.18 → 1); a clash flashes the other action's box red twice and its default key pops back in 0.35 s later | `UIStroke` colour + `Visible` blink; `UIScale` pop |
| M7 | **RESET** | the button squashes; the row flashes white and its value glides back (0.3 s) | `Color` flash on the face; value tween |
| M8 | **RESET ALL** | first press: the label becomes "SURE?" and the button pulses with a warm glow for 2.5 s; second press: a wave runs down the tab (each row flashes and glides back 30 ms after the one above), then a toast "GENERAL back to defaults" | same parts; toast through the existing `app.Toast` |
| M9 | **Close** | the X turns 90° on hover; on press the list folds up from the bottom row (14 ms apart, 0.13 s each), the info panel slides out right, tabs lift away right to left, the backdrop fades; about 0.4 s | reverse of M1; `Hide` runs after the fold |
| M10 | **Scroll** | smooth (eased at 16/s); the scrollbar thumb widens while hovered or dragged | ScrollingFrame `CanvasPosition` tween; thumb is the design's bar |
| M11 | **Crosshair preview** | the scene eases in from ×1.08 when the tab opens; the crosshair pops on each change | `UIScale` |
| M12 | **Sounds** | the menu's existing cues: tab, toggle, slider tick, key captured, clash (error), reset, close, on the Interface volume | `app.Cue` (Menus) |

## 7. Devices and places

- **Lobby and match** both open the same panel. In a match the game keeps running (it's online): your character stops
  taking input, the cursor is free, the world gets a light blur (BlurEffect 6) and a 38 % dim so you can still see
  danger (D15). Closing returns the camera and controls at once.
- **PC 16:9 / 16:10 / ultrawide:** the panel is authored at 1920×1080 with a `UIAspectRatioConstraint` and centred;
  the import checks 11 sizes (§9 M1).
- **Phones (UI scale < 0.45):** C12 layout; descriptions live in the slide-up sheet.
- **Console:** the gamepad focus chain of §5.6; the bind boxes become read-only pad glyphs.

## 8. Decisions (★ = recommended; the preview and videos show the ★ choices)

| # | Question | Options |
|---|---|---|
| D1 | Selected tab | **★ A** lighter face + a white underline that slides between tabs · B white tab, black text · C red tab (red is used for RESET / close) |
| D2 | Numbers for settings that already exist | **★ A** keep the game's ranges and units (sensitivity 0.2–3, FOV 65–100 horizontal with 82 default, volumes 0–100) so saved values and specs stay right · B your frame's numbers (FOV 60–90 vertical with 70 = about 102° horizontal, a much wider view than today; sensitivity 0–2; volumes 0–2): needs a value conversion for every player |
| D3 | The 12 settings the frames leave out | **★ A** keep them as rows in GENERAL (GAMEPLAY / AUDIO / new GRAPHICS) in your row style, with the 4-pill choice row · B drop them (players lose Invert Y, colour-blind inks, graphics quality…) · C a 5th tab "MORE" |
| D4 | Third Person Camera row | **★ A** stays Studio-only as you decided on 2026-10-11 (live players always third person; the row is hidden on live servers) · B turn first person on for live games (needs a live first-person check) |
| D5 | Crosshair settings vs the 6 per-gun crosshairs | **★ A** restyle every gun's crosshair (dot, thickness, colour, outline on all; bar length on the cross styles) and keep the shapes (sniper brackets, shotgun ring) · B one cross for every gun once you change anything |
| D6 | Crosshair defaults | **★ A** today's look (Dot 3, Bar 3, Length 8, white, outline on at 0.2) · B your frame's numbers (Length 9) |
| D7 | Which devices can rebind | **★ A** keyboard and mouse; controller shows its layout read-only; touch explains the buttons · B also controller buttons (pad combos and long-press pairs make this much bigger) |
| D8 | When a key is already used | **★ A** it moves; the other action gets its default back if free, else shows "NO KEY" · B swap the two keys · C refuse and flash red |
| D9 | Which actions can be rebound | **★ A** the 20 rows of C8 (COMBAT 6, MOVEMENT 3, EQUIPMENT 4, INTERFACE 5); WASD, Esc, K and Super Jump 1–9 stay fixed · B also WASD |
| D10 | Drop, Interact, Aim = Q, Slide = SHIFT from the frame | **★ A** removed / changed as in C8 (no drop or interact action exists; Q is the Special and SHIFT is squid) · B keep Drop / Interact as greyed "coming soon" rows |
| D11 | RESET ALL | **★ A** the tab you're on, after "SURE?" · B every tab at once |
| D12 | Credits | **★ A** your rows (spelling fixed) + LICENSES with the INKWAVE MIT notice · B keep today's Credits text |
| D13 | Version line | **★ A** live: "v<place version> (BETA) • <your country> • <ping> ms", ping every second (Roblox can't tell a game the server's region, so it shows your country) · B hide it |
| D14 | The SPAWN splat wipe on open (live since 2026-10-13) | **★ A** keep it, as you asked then; the dropdown starts as the wipe's hole opens · B no wipe for Settings (opens in 0.7 s instead of about 2.5 s; no ink at all, as "no slime effects" could mean) · C the short "Reveal" wipe (0.9 s) |
| D15 | In a match | **★ A** light blur 6 + 38 % dim, the match keeps going · B no blur |
| D16 | Phones | **★ A** list full width, the info panel as a slide-up sheet · B no info panel on phones (like today's compact rule) |

## 9. How it gets built (only when you say so)

**M0 Figma.** Copy the 4 groups into **"InkShotSettings · Build"** (one 1920×1080 frame: the shared shell + the 4 tab
pages as layers) and draw C1–C12 with the chosen decisions, plus the States board. Your 4 groups stay as they are.

**M1 Import.** `figma-roblox-ui-import` skill → `StarterGui.UI.Drafts.SettingsScreen_InkShot`: row prototypes per kind
(Header, Slider, Toggle, Choice, Bind, Credit) as templates, the info panel, the preview box, the tabs, X, RESET,
RESET ALL, version; the mock background and Roblox top bar skipped. Checked at 11 sizes.

**M2 Data.** `SettingsConfig` + 13 fields (AimSensitivity, AimFovScale, ToggleAim, WeaponsVolume, MovementVolume, the
8 crosshair fields), `Types.Player`, both schemas, `InputCamera/Settings` and `Data/Settings` specs, RemoteFuzz.
`KeyBinds` profile field + `RequestSaveKeyBinds` (schema v12).

**M3 Systems** (can run as 4 parallel sessions, like GameplayNew; each behind its own `Enabled` switch):
- camera / zoom: aim sensitivity, aim FOV scale, toggle aim;
- audio: the Weapons and Movement buses and the cue mapping;
- crosshair: `CrosshairRig` overrides + the preview rig;
- input: rebinding (`InputBindings.Rebuild`, CAS rebind, Tab / L / Alt readers, `BindsChanged` → Glyphs, KeyHints,
  HudKeycaps, lobby key texts).

**M4 Binder.** `Menus.Screens.SettingsInkShot` (+ `SettingsMotion` for §6) behind the facade:
facade → **SettingsInkShot** (template attribute `Design = "InkShot"`) → SettingsDesigner (today's, the V1 rollback)
→ SettingsClassic. It keeps the facade contract (`Id`, `Root`, `Gui`, `Show`, `Hide`, `Step`, `DefaultFocus`,
`HandleAdjust`, `HandleTab`, `Destroy`), the gamepad chain, the `SettingsBound` guard and the Menus DevBridge, and adds
DevBridge verbs `Tab / Press / Drag / Bind / Reset / State` for playtests.

**M5 Go live.** `roblox-ui-go-live` skill: today's template → `Drafts.SettingsScreen_Pre_InkShot`, the new one becomes
`StarterGui.UI.SettingsScreen` (same name, so the screen count stays 21), `swap.lua` / `rollback.lua`, CHANGES.md.

**M6 Specs.** New: `Menus/SettingsInkShot` (template contract, **no dead buttons**: every GuiButton has a handler and
every row reaches its setting), `Input/Rebind` (storage, clash rule, reserved keys, glyph refresh), `AudioFX/Buses`
(Weapons / Movement), `Hud/CrosshairSettings`. Updated: SettingsDesigner, SettingsBinding, SettingsVisibility,
InputCamera/Settings, Data/Settings, NetValidators, MenusSmoke, AudioMath, ZoomInput, Coverage, Glyphs, HudText,
InputProcessor, UiScreens / Contracts / UiTemplatesLive (count unchanged). Suites through the async runner.

**M7 Playtest.** Lobby: K, the gear, every tab and button by click and keys. Match (DEV Turf War + a rotation round):
open with K and the HUD key, rebind Reload to T and reload with T, change the crosshair and see it on the guns, lower
Weapons volume and fire, toggle aim with RMB, aim sensitivity / FOV scale while zoomed. Rejoin: settings and binds
kept. Touch and pad through the device overrides. Then CHANGES.md.

**Risks**
- Rebinding touches the input core (frozen config, load-time clash check, 7 specs that pin keys). It goes behind a
  `Rebind.Enabled` switch: off = today's fixed keys.
- Moving sounds to two new buses changes the mix slightly (the Effects bus loses its compressor "Glue" for them); the
  new buses get the same compressor.
- Other sessions edit the HUD and input files: re-pull with checksums before every push (Studio was offline for this
  map).

## 10. Videos (`videos/`)

| File | Length | What it shows |
|---|---|---|
| `settings_general.mp4` | 22 s | lobby: K opens it (the dropdown), hover → info panel, drag and click sliders, OFF / ON, FOV, Toggle Aim, scroll to AUDIO and GRAPHICS, the Quality pills, RESET, RESET ALL → SURE? → wave, the X folds it up |
| `settings_crosshair.mp4` | 17.5 s | the tab switch, the live crosshair preview while dragging size and colour, stroke OFF / ON and transparency, RESET ALL back to today's white crosshair |
| `settings_controls.mp4` | 18.5 s | rebinding Reload to T, giving T to Melee (Reload flashes and gets R back), Esc cancels, Backspace clears, scrolling MOVEMENT / EQUIPMENT / INTERFACE, RESET ALL |
| `settings_match.mp4` | 12 s | in a match: K opens it over the game (blur + dim), CREDITS widens the list and hides the info panel, back to GENERAL, Esc closes |

The videos start after the opening wipe (D14) so the dropdown is easy to see. The Roblox top bar, the match HUD keys
and the backgrounds are mock-ups for context.
