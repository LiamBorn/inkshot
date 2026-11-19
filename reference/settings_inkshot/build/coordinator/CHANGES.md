# InkShot Settings: coordinator record (2026-10-15)

**Request (user, 2026-10-15):** "Now Build this with your recommendations · import this into studio · after it's imported
start to work on it · anchor point 0.5 & 0.5 · replace the current [settings] with this one under WIP" + "open multiple
chats/worktrees to speed up the process". ("Replace the current loadout" in the message was read as the Settings panel,
like "Equipping Frame" in the plan request.) All ★ decisions of `../../PLAN.md` §8 are built.

## What is live in WIP

- `StarterGui.UI.SettingsScreen` is the **InkShot design** (attribute `Design = "InkShot"`; Figma InkShotSettings1-4
  → "InkShotSettings Build" 939:146). Today's Figma 577:146 panel is parked as
  `StarterGui.UI.Drafts.SettingsScreen_Pre_InkShot` (attribute `Parked`). Same screen name, so Keys.UiScreens,
  ScreenPolicy (layer "Settings", DisplayOrder 57, modal, free cursor, OpenWipe) and the screen-count specs (21) hold.
- Every open route is unchanged (K, lobby gear, HUD "Settings [K]", touch SETTINGS, pad Start → UIController:OpenMenu).
  The Settings facade binds `Menus.Screens.SettingsInkShot` for a template with `Design = "InkShot"`, else
  `SettingsDesigner` (the rollback), else the code-built `SettingsClassic`.

## Figma (M0) and import (M1)

- Build frame **"InkShotSettings Build"** (group 939:300 → frame 939:146) at (6220, 1500) on the InkShot page, under
  InkShotSettings1. Cloned from the user's layers (their four groups untouched): tabs + white **Underline** (C2), the
  50 px red **CloseBtn** (C5), the List with one prototype per row kind (HeaderRow, SliderRow, ToggleRow with
  OnBtn / OffBtn, **ChoiceRow** with Opt1-4Btn (C7), BindRow with MainBtn / SpareBtn + hidden MouseLeft / MouseRight,
  CreditRow with PlayerName / Role), the Scrollbar, the crosshair InfoPanel (Preview without its crosshair, InfoHeader,
  Description, ResetBtn), ResetAllBtn and the Version line. Pills and key boxes use **linear** gradients (C3) so the
  game can recolour them (on / off / grey).
- Imported with the figma-roblox-ui-import skill → `Drafts.SettingsScreen_InkShot`, then swapped live (below).
  Export folder `reference/settings_inkshot_figma_export/`: plan hash MATCH (12837 chars), 13 pictures → 10 uploads
  (tab icons, mouse parts, preview scene), **11 sizes: no section off screen, 0 overlaps, max error 0.00 px, inner
  worst 0.00 px, every ImageLabel has its image, anchors not 0.5,0.5: 0**. The TEMP Figma page was deleted.
- Template fixes after the import: `Design = "InkShot"`, ScreenInsets CoreUISafeInsets + IgnoreGuiInset false (as the
  live screen), the live screen's **Backdrop** copied at 0.62 transparency (D15: a 38 % dim), the Description capped at
  20 design px (`BaseMaxTextSize`, top aligned, LineHeight 1.2).

## Data (M2), done before the helper chats started

| Script | Change |
|---|---|
| `Shared.Config.SettingsConfig` | + 13 fields: AimSensitivity 0.2–3 (1), AimFovScale 0–1 (1), ToggleAim (false), WeaponsVolume / MovementVolume 0–1 (1), CrosshairDot 0–10 (3), CrosshairWidth 0–10 (3), CrosshairLength 0–30 (8), CrosshairR/G/B 0–255 (255), CrosshairOutline (true), CrosshairOutlineT 0–1 (0.2). Version stays 1 (profiles reconcile field by field). |
| `Shared.Types.Player` | PlayerSettings + the 13 fields |
| `Menus.Model.SettingsLayout` | rows for the 13 fields in the old groups (Controls / Camera / Audio / Graphics) so the rollback panel still lists every field; new Format "Number" (step 1) |
| `Tests.InputCamera.Settings.spec` | CONTRACT_KEYS + the 13 keys (sorted) |

## The panel code (M4)

| Script | Bytes | Checksum | What |
|---|---|---|---|
| `Menus.Model.InkShotLayout` (new) | 13401 | 2887679412 | the 4 tabs, headers, rows, info texts, number display, key names, the INKWAVE MIT notice, FALLBACK_BINDS |
| `Menus.Screens.SettingsInkShot` (new) | 75724 | 3268790669 | the binder + motion (below) + DevBridge `InkShotBridge` (BindableFunction in the screen clone); volume sliders play a sample cue on release (ShootShooter / StepInk / SplatSmall / UiClick) |
| `Menus.Screens.Settings` (facade) | – | was 3116755172 | 4 hunks: require SettingsInkShot; `Design == "InkShot"` → SettingsInkShot.new; `Kind()` returns "InkShot"; header note |
| `Tests.Menus.SettingsInkShot.spec` (new) | 13747 | 2065958389 | 19 tests |
| `Tests.Menus.SettingsBinding.spec` | – | 1489754875 → 566959647 | AUDIO rows + Weapons / Movement |
| `Tests.Menus.SettingsVisibility.spec` | – | 772778259 → 3926205617 | template() → the parked panel once InkShot is live; new rows in the expected lists; slot check only for design slots |
| `Tests.Menus.SettingsDesigner.spec` | – | 1478834482 → 4217272128 | template() → the parked panel once InkShot is live |

Copies: `../code/new/` (pushed sources, smoke.lua, look.lua, swap.lua, rollback.lua), `../code/received/` (before /
after of the edited specs and the facade), `../code/mirror/` (the 120 settings / menu / spec sources pulled first).

**How the panel behaves (PLAN §5–§6):**
- **Open = list dropdown.** Every row of every tab is built at bind (the screen fades record transparencies; nothing is
  cloned mid-fade). On open (as the SPAWN wipe's hole opens, D14 ★A; at once without the wipe) tabs drop in 0.05 s apart,
  the X pops with a quarter spin, **each row's slot grows from 0 to its height in 0.2 s, 35 ms after the one above**,
  the info panel slides in, RESET pops, RESET ALL rises, the version line appears; the world gets a camera
  BlurEffect 6 (D15). Close folds the list up from the bottom (14 ms apart), then `UiScreens:Hide` 0.3 s later.
- **Tabs:** lighter face + white underline sliding between tabs (D1); the old rows fold, the new ones unroll (25 ms);
  CREDITS hides the info panel and RESET ALL and widens the list to 1217 px.
- **Rows:** hover / focus lighten the row, grow a white left bar, nudge the label, and switch the info panel (header
  text slides, description types in). Sliders: knob kept inside the track (C4), grows while held, glides on a track
  click / reset. OFF / ON and choice pills: the picked side lights up (green, or red for OFF), the other goes grey, a
  shine sweeps across. Key boxes: blinking white ring, "•••", 5 s timer bar, the new key pops in, a clash flashes red.
- **Buttons:** tabs / Q E / LB RB, red X / Esc / K / B, RESET (the info-panel row), RESET ALL ("SURE?" for 2.5 s,
  then a wave down the tab + toast), sliders by drag / track click / left right, pills by click / left right / Enter,
  key boxes by click / Enter, wheel / touch-drag / gamepad-focus scrolling. Only motion is written at runtime
  (Size / Position / Rotation / colours / Visible / Text / MaxVisibleGraphemes).
- **Devices:** Camera Sensitivity edits the current device's field; Aim Assist only on pad / touch; Toggle Aim only on
  mouse + keyboard; Third Person Camera only in Studio (D4 ★A). Every part, runtime ones included, is anchored 0.5, 0.5.
- **Feature detection:** CONTROLS uses `Shared.Input.KeyBinds` + `KeyBindsController` (settings-rebind) when present,
  else today's keys read-only; the CROSSHAIR preview uses `MatchHud.Screens.CrosshairPreview` (settings-crosshair) on
  the Preview box, else a simple drawn cross. UiFx keeps sounds / ring on the buttons animated by Size but not its own
  hover / press scale.

## Helper chats (M3; each has its own CHANGES.md + rollback switch)

| Chat | Record | Switch |
|---|---|---|
| settings-zoom | `../zoom/CHANGES.md` | `AimSettingsEnabled` on WeaponController.AimSettings |
| settings-audio | `../audio/CHANGES.md` | `SplitBuses` on AudioController |
| settings-crosshair | `../crosshair/CHANGES.md` | `UseSettings` on CrosshairRig (`CrosshairStyle = "Classic"` still the old crosshair) |
| settings-rebind | `../rebind/CHANGES.md` | `Enabled` (see its record) |

## Tests

- Edit smoke (`../code/new/smoke.lua`): SMOKE PASSED (21 GENERAL rows, sliders, toggles, RESET, RESET ALL, tabs,
  0 anchors off).
- After the swap: **Menus 169 / 0** (SettingsInkShot 19 new), **UIKit 129 / 0**, **InputCamera 154 / 0**,
  **Data/Settings 7 / 0**; Data/NetValidators 4 / 0, RemoteFuzz 1 / 0 before it.
- Visual (Edit, the real template bound): GENERAL, CROSSHAIR, CONTROLS, CREDITS match the Figma frames
  (`../captures/`).

## Full suite and live playtest (after all four helpers finished)

- **Full suite:** 5842 passed, **7 failed (the known 7)**, 92 skipped: the six tween / ooze / shine timing specs that
  fail while Studio isn't drawing (Lobby/LobbyDrips, LobbySpawnShine ×2, UIKit/UiFx ×2, UiFxOoze) + Maps/TestingMap
  validation. Nothing new.
- `Types.Player.ProfileView` + `KeyBinds: { [string]: { string } }?` (asked by settings-rebind; schema v12).
- **Live playtest** (lock taken; Studio in the background: viewport 1×1, RenderStepped 0/s, Heartbeat 61/s):
  - Lobby: the menu DevBridge "Open Settings" → `PlayerGui.SettingsScreen` Design InkShot, bound; the dropdown finished
    (phase open; the binder steps on Heartbeat), 21 GENERAL rows (Studio), KeyBinds + CrosshairPreview detected,
    camera blur 6. FOV slider → 100 and AimFovScale → 0.5 reached SettingsController; Toggle Aim ON; Quality High;
    RESET → FOV 82. Tabs: CROSSHAIR 11 rows, CONTROLS 22 rows (18 actions), CREDITS 14 rows. Crosshair Length 0.5 →
    15 in SettingsController; the CrosshairPreview holder sits in InfoPanel.Preview. Rebinding through the panel:
    Reload → T; T to Melee's spare → Reload back on R (D8), Melee F,T; Esc cancels; K refused (reserved). RESET ALL
    "SURE?" then resets on every tab: binds and settings back to the defaults. **0 anchors off 0.5, 0.5** (runtime parts
    and the preview included). Close: panel off, phase closed, blur removed.
  - Match (RotationService "Deploy", CTF on TidewaterPlaza): AudioController Routes ShootShooter → Weapons,
    StepInk → Movement, SplatSmall → SFX; Buses Weapons = Movement = SFX = 0.7837, Master 0.7155; the panel's
    Weapons slider at 0 → Weapons bus 0, SFX unchanged. The panel opens in the match (blur 6). Reload → T saved
    (KeyBinds Unsent → false ≈ 1 s later), reset back to R before leaving.
  - Logs: the profile migrated v11 → v12 on join, autosaves OK, no errors from the settings code (UIBlox
    FoundationProvider warnings are Roblox core noise).
- **Not verified (needs Studio in front, i.e. drawing):** the motion itself on screen; the HUD crosshair restyling in a
  match (the rig draws on RenderStepped); zoom feel (AimFovScale / AimSensitivity / Toggle Aim with real clicks); the
  HUD keycaps showing a rebound key (they refresh on the HUD step); real key presses through the capture
  (Q / E / Backspace / Enter / mouse buttons); LCTRL sliding; a rejoin keeping the settings and binds; RemoteFuzz in a
  playtest; phones and gamepad.

## On-screen playtest (Studio in front, 2026-10-15 17:22-17:46, lock taken + released)

Studio drawing (~12-16 fps, 1919x1080, GuiInset 58). Every check used real input through `user_keyboard_input` /
`user_mouse_input` (mouse coordinates are GUI space: the tool adds the inset). Captures: `../captures/play_*.jpg`.

| Check | Result |
|---|---|
| Open with a real **K** (lobby) | PASS. Recorded timeline: the screen waits ~0.9 s for the wipe hole, tabs drop 131 → 157 → 155 px (overshoot), rows unroll one by one (header / Camera / Aim 0.9-1.2 s, Camera Shake = row 9 by 1.46 s), X spins −90° → 0° in ~0.35 s, info panel slides 1183 → 1137 px, RESET ALL last. World blurred behind. |
| Close with a real **K** | PASS. Rows fold from the bottom (Inspect → Reload → Shoot → header) in ~0.2 s, screen off at 0.94 s, blur removed. Red **X** by a real click also closes. |
| Hover (real mouse) | PASS: hovering a row switches the info panel (CAMERA SENSITIVITY → AIMING FOV SCALE). |
| Tabs by real clicks | PASS (CONTROLS, GENERAL, CROSSHAIR). The panel reopens on the last tab. |
| Wheel scroll (real) | PASS: 12 wheel notches 1004 → 138. |
| Real slider drags | PASS: Aiming FOV Scale knob dragged to the middle → exactly 0.5; Aiming Sensitivity → exactly 2. Toggle Aim ON by a click. |
| Key capture, real keys | PASS. Click Reload's box → white ring + "•••" + timer; real **T** → Reload = T. Real **Q** into the spare → Reload T,Q, **tab stayed CONTROLS** (Q does not switch tabs while capturing), Special kept 4. **Backspace** cleared the spare. Real **right click** into the spare → "RMB moved from Aim · Aim has no key now"; put back by Backspace + a right click on Aim. **K** while capturing → "K is RESERVED", panel stays open. The 5 s capture timer ran out once (a slow screenshot in between): cancelled as designed. |
| Real **Esc** | Roblox owns Esc on desktop: it opens the Roblox system menu (`GuiService.MenuIsOpen` true) for every screen in the game, so it neither closes the panel nor reaches the game. A capture in progress is cancelled by the menu opening (that is how "Esc cancels" works live). Close with K / X / pad B. |
| Rejoin (stop + start play) | PASS: AimFovScale 0.5, AimSensitivity 2, ToggleAim on, crosshair 15 / 5 / (255, 51, 204), and the binds (Reload T, Special 4 only) all came back from the profile. |
| HUD crosshair restyle | PASS: Ink Sniper brackets + dot and Ink Pistol cross + dot drawn in the panel's pink, the pistol's bars at the new length / width (captures `play_match_*`). The CROSSHAIR tab preview matched. |
| Zoom feel (real right clicks, Toggle Aim on, AimFovScale 0.5) | PASS: one click latched the zoom (stayed ~4 s after the button was up), the next click ended it. Ink Sniper scope −40 → **−20** (camera FOV 52.1° → 36.1°, eased in ~0.7 s, out ~0.8 s). Look scale while zoomed 1.334 at AimSensitivity 2 vs 0.667 at 1 (exactly ×2); hip-fire look untouched. |
| Rebound key in the HUD + real press | PASS: key bar and action list read "Reload [T]"; CAS `Inkwave.Reload` = T, ButtonX; a real **R** does nothing now; after a sniper shot (Ammo 4) a real **T** started the reload 40 ms later, back to 5 after ~2.4 s. After RESET ALL the HUD caps read **R** again on the next deploy (they refresh on the HUD step). |
| **LCTRL** slide | PASS: `Inkwave.Slide` = C, LeftControl. Real D + LeftControl → slide active 30 ms after the key (Count 1, speed burst 37.7, camera dip 1.0), ended early on enemy ink as designed. (Two earlier tries were refused "EnemyInk": the bots had inked the spawn exit.) |
| Panel in a match | PASS: opens over the match-end results with the saved values. |
| Restore | RESET ALL (real double clicks, "SURE?") on GENERAL, CROSSHAIR, CONTROLS: all 30 settings back to their defaults (OnboardingDone stays true: a profile flag, not a panel row), no key overrides, saved (Unsent false). |

**Side effects on the Studio test profile (LiamBorn, DataStore `InkwaveProfiles_Studio`):** two rotation rounds played
(CTF loss: +77 XP, +12 coins; CTF round 2: +421 XP, +67 coins shown on the results). Settings and binds are back to the
defaults.

**Testing lesson:** `LobbyController.DevBridge:Invoke("Deployed")` is NOT a getter: it simulates the server's answer
(no argument = false) and sends the client back to the lobby while the server keeps the player deployed. Read
`Player:GetAttribute("Deployed")` instead. (It cost one confusing deploy here; not a game bug.)

**Still not verified:** RemoteFuzz inside a playtest; phones (touch) and gamepad on screen; first-person view zoom feel.

## Rollback

`../code/new/rollback.lua` (template swap only): the 577:146 panel goes back live, the InkShot one back to
`Drafts.SettingsScreen_InkShot`. The 13 fields stay (both panels list them). Each helper's switch turns its system off.
