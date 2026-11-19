# Settings (NewInkShot, 5 tabs) in Roblox: look, motion and scaling plan

**BUILT + LIVE in WIP (2026-11-19, not published; playtested on screen 2026-11-19 in the lobby and a bot duel)** — the user: "Build it". `StarterGui.UI.SettingsScreen` is this design
(`Design = "Tabs"`, Menus.Screens.SettingsTabs); FinalSettings parked as `Drafts.SettingsScreen_Final` (rollback:
`build/lead/rollback.lua`). Records: `build/lead/CHANGES.md` (+ `build/binder/`, `build/systems/`, the import
`reference/settings_tabs_figma_export/README.md`).

2026-11-18 · plan. **All ★ picks chosen and applied 2026-11-18** (the user: "Add the ★ picks"): in your five Figma boards, the preview and every video (§0).

**Plan page:** https://claude.ai/artifact/UpGYfBBzh71b9ue47wxrj6 (private; first round 2026-11-18).

The user (2026-11-18): "Now create a Detailed plan for the new settings using the same skill for the lobby HUD 1. Settings
Frame is within Figma > SplatoonUI > InKShotNew (Look at image)". Their screenshot: `source/user_screenshot.webp`.

**Figma** (Splatoon UI `6bTQxv11dp3IMSu63qjgwm` → page **NewInkShot** `2214:918`): your five copies on the baseplate
background, each a GROUP named "LobbyHUDNewPolished1" (exactly 1920 × 1080 since the 11-18 `Board Clip`; before it, 2680 × 2126 because the square overlay's mask rect was unclipped; the
board is the 1920 × 1080 `Background` rect inside):

| Tab | Group | Board origin (Background) | Window top-left on the board |
|---|---|---|---|
| GENERAL | `2400:367` | (-8354, 3977) | (447.1, 100.3) → (385.6, 130.1) |
| VISUALS | `2400:728` | (-6130, 4018.6) | (388.0, 122.4) → (385.6, 130.1) |
| KEYBINDS | `2400:1131` | (-6148, 5204.6) | (388.0, 122.4) → (385.6, 130.1) |
| CROSSHAIR | `2400:1386` | (-8271, 5196.6) | (379.0, 130.4) → (385.6, 130.1) |
| AUDIO | `2400:1602` | (-7110, 6324.6) | (379.0, 130.4) → (385.6, 130.1) |

They are copies of the 11-17 boards (`2299:2`: 2294:571 / 2296:138 / 2296:296 / 2297:100 / 2297:238), placed on the lobby's
Background + Server Status + Square Overlay. In your copies the tab dots and the panel grain are gone (only their empty masks
remain), and Crosshair / Audio gained a scroll bar.

**Motion reference:** no recording was given, so the plan uses **your live Settings' motion**: the `SettingsMotion` numbers the
FinalSettings build shipped on 11-02 (measured then from your Mamba recording). Every control ≤ 0.3 s (the reset glide 0.38 s
and the wheel scroll 0.42 s are the live values), a whole open ≈ 0.7 s after the SPAWN wipe.

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with your Figma geometry and art, Luckiest Guy and the
game's values):

| Video | What it shows |
|---|---|
| `tour.mp4` (17.6 s) | Today's lobby → the gear → the SPAWN wipe (menu speed) → M1 open → hover rows → SCROLL WHEEL EQUIP off → drag FIELD OF VIEW → VISUALS → a dropdown → KEYBINDS + scroll → CROSSHAIR → AUDIO → − twice → RESET TAB → SURE? → the X → back in the lobby |
| `tour_halfspeed.mp4` (35.2 s) | The same at half speed |
| `controls.mp4` (17.2 s) | Hold + to repeat · drag · toggles off / on · PARTY INVITES (the last row opens upward) · VISUALS toggle + DAMAGE MARKER TYPE · CROSSHAIR colour palette + preview · OVERRIDE SPECIAL · AUDIO drag |
| `keybinds.mp4` (13.4 s) | Rebind INSPECT ITEM · the clash rule (F moves to RELOAD, INSPECT gets V back) · the trash unbinds SLIDE · the 10 live binds below · Esc cancels · RESET TAB |
| `console.mp4` (15.0 s) | TV, ×0.92 title-safe: Start/Menu opens it, focus outline, ▲▼ ◀▶ A, RB / LB tabs, a dropdown by pad, KEYBINDS read-only, the colour palette by pad, B closes |
| `phone.mp4` (13.6 s) | Phone 844 × 390 pt (touch): the gear → the open, tap a toggle, drag, swipe to scroll, VISUALS dropdown, AUDIO −, the X |
| `scaling.mp4` (11.0 s) | The same screen on PC 16:9, ultrawide 21:9, tablet 4:3, console / TV and phone, all switching tabs together |

Every number in this plan is the value the videos use. Stills: `page/stills/` (the five tabs, the kept rows, Figma vs preview).

---

## 0. ★ picks applied (2026-11-18, the user: "Add the ★ picks")

Every ★ in §8 is now your choice. What changed, board by board (Figma edited under the shared `.figma_lock`, then released;
the first round's videos are in `videos/v1_before_picks/`, its stills in `page/stills_before_picks/`, its board renders in
`figma/frames/v1_before_picks/`):

| Board | Figma changes |
|---|---|
| all five | `Board Clip` (1920 × 1080 mask, index 0): each group is now exactly 1920 × 1080 (D19) · `World (preview only · D18: the live world behind, blurred)` = a blurred copy of your Background above it (your Background untouched) · the Settings Window centred at (385.6, 130.1) (D1) · the divider 9 px after the list, the info panel at +589.1 (D2) · status line "United States · … · Version 1345" (D9, your Party Invite samples) · info titles in Luckiest Guy at a 24 px cap height (D6) · the scroll bar sized to the list (D17) · a hidden `Foot (hidden until usable · D11 LOBBY / D12 RESET TAB)` in the info panel |
| GENERAL `2400:367` | values 82 · 1.00 · 0.11 with their fills (D7) · AUTO FIRE and SAFE AREA hidden, the rows close up (D14; SAFE AREA's value now fits: TV ONLY, D8) · the list at the top (your frame showed it scrolled 26 px) · 9 kept live rows: MOUSE SENSITIVITY, AIM SENSITIVITY, AIM ZOOM, INVERT CAMERA, AIM MODE, TOGGLE SQUID, CAMERA VIEW, UI SCALE, PARTY INVITES (D13) · keeps your hovered TOGGLE MATCH INFO |
| VISUALS `2400:728` | SHOW VERIFIED BADGE hidden (D14) · DAMAGE MARKER TYPE = STACKED (D21) · 4 kept rows: GRAPHICS QUALITY, PARTICLES, CAMERA SHAKE, SHOW FPS · the info panel shows SHADOWS (D22) · a scroll bar added |
| KEYBINDS `2400:1131` | USE ITEM → SHOOT, the blank boxes → RMB · SPACE · LMB, CTR → LCTRL (D10) · the 10 live binds below SLOT 2 · the info panel shows AIM DOWN SIGHTS |
| CROSSHAIR `2400:1386` | 5 kept rows: DOT SIZE, LINE WIDTH, LINE LENGTH, OUTLINE, OUTLINE OPACITY · the info panel shows COLOR |
| AUDIO `2400:1602` | volumes 80 % · 60 % · 85 % with their fills · VISUALIZE SOUND EFFECTS hidden (D14) · 5 kept rows: WEAPONS, MOVEMENT, UI SOUNDS, HIT SOUNDS, MUTE IN BACKGROUND · the info panel shows MASTER VOLUME |

Hidden rows stay in Figma (`visible = false`), never deleted: show them again when their systems exist. Behaviour-only
picks (nothing to draw): D3 pace, D4 no ink, D5 Builder Sans (the importer turns Inter into Builder Sans Bold), D15–D16,
D20, D23–D26. Figma vs preview after the picks: 2.3–4.4 / 255 (`page/stills/compare_*.jpg`).

---

## 1. The pace (no recording: your live Settings' numbers)

Your 11-02 Mamba recording, as measured for FinalSettings (`reference/final_settings/PLAN.md` §1), and the live module built from it
(`Menus.Model.SettingsMotion`, code map §E11):

| Moment | Mamba (measured 11-02) | Live SettingsMotion (11-02 build) → this plan |
|---|---|---|
| Open | tabs ~50 ms apart, panel ~200 ms, rows ~40 ms apart, ≈ 0.6 s | tabs 0.16 fade / 0.24 slide, 50 ms apart · panel 0.22 fade + 0.28 scale 0.97 → 1 · rows 0.17 / 0.24, 40 ms apart from +0.21 · the X +0.43 · ≈ 0.7 s |
| Hover | the button grows ~5 %, glow brightens | peak 1.05, 0.12 s Quad Out (no glow here: your hover rule) |
| Press | — | 0.94 in 0.07 s Quad Out, back 0.17 s Back Out |
| Tab switch | — | old rows 0.09 s Quad In · new rows 0.16 / 0.23 s, 35 ms apart from +0.09 · pop 1.05 (0.30 s Sine) |
| Close | a fade, ~150 ms | rows fold bottom-first (0.11 s, 22 ms apart), then the screen 0.17 s Cubic In to 0.985 · no wipe |
| Never | bounces on whole panels, loops, idle motion | the same: a calm screen at rest |

---

## 2. Your earlier picks this plan keeps

- **10-13** (ui-frame-open-wipe): menus open with the SPAWN splat wipe; **no wipe on close.** **11-06** (wipe-speed): menus run
  it 3× faster (Speed 3, Hold 0.1, ≈ 0.8 s). The open's stagger starts at the wipe's reveal.
- **10-15 / FinalSettings D1:** the rows drop in after the wipe ("list dropdown").
- **FinalSettings D2:** every control ≤ ~0.3 s. **D3** (your D2 of 10-15): values in the game's units (82, not "85.0").
- **FinalSettings D12:** live settings a new design drops become extra rows on their natural page (§4c: ~30 rows kept).
- **FinalSettings D13 / D14 / D15 / D16:** a touch layout · console ×0.92 with glyphs and a focus ring · no key binds on touch ·
  auto-save.
- **10-15 D11:** RESET resets the page after a SURE? press (kept as RESET TAB, D12).
- **11-10** (KeyBinds): LOBBY in Settings is the only way to leave a match while alive (kept, D11).
- **11-10** (camera-view-setting): CAMERA VIEW 1ST / 3RD PERSON stays (a kept row, default 1ST PERSON).
- **11-17, NewInkShot screens:** no ink splats ("Remove the ink splats within the plan", applied since to every NewInkShot
  plan). This screen has none either (D4). If ink ever comes back, your **11-04** rule applies: a button's splat at its LEFT
  end, only on click, in the button's own colour.
- **11-04** (hide-until-available): LOBBY and RESET TAB stay hidden until they can be used, then pop in.
- Hover keeps your Figma colours: motion only (grow, outline), never a recolour. A calm screen at rest: no idle loops.
- **10-12:** Reduce Motion is ignored game-wide (`HonorReducedMotion = false`), so all of this plays for everyone.
- **Party Invite D4 (11-17):** the status line is the match HUD's ServerStatus module, PC / console only (D9).
- **Your 11-18 copies:** the tab dots and the panel grain are removed → removed here too. The square overlay stays.
- **Fonts (11-18 lobby round):** Luckiest Guy draws lowercase as small capitals; every text keeps its own case.

---

## 3. How it will look in Roblox

**Text**

| Your frame | Roblox | Notes |
|---|---|---|
| Luckiest Guy: tabs 30.6–31.3, row titles 20.6–29.6, dropdown values 20.1–21, keys 29.7–31.3, the X 46, status line 16.3–21.1 | `Enum.Font.LuckiestGuy`, the same sizes | Roblox's LuckiestGuy measures the same as Figma's |
| Inter Bold captions 11.6–15.4, #9C9BA6 | **Builder Sans Bold** (D5) | Roblox has no Inter; the preview fits each caption to your box |
| Montserrat ExtraBold values 23.7–25.2, #060707 | Montserrat family, weight Extra Bold | a cloud face Roblox loads on demand; the preview stands in Black |
| Montserrat SemiBold descriptions 19.1–19.3, #B9B6BD, line height 22.08 | Montserrat family, weight Semi Bold | cloud face; the preview stands in Bold |
| Titan One info title 26–35.1 | **Luckiest Guy** at your 24 px cap height (D6) | Roblox has no Titan One |

**Shapes.** Every slanted quad (tab plates, rows and their rims, − / + buttons, the track and fill, value boxes, the toggle
pill and knob, the dropdown box, the swatch, the foot plates) is an uploaded white picture tinted with `ImageColor3`, so a
state change is a colour tween, not a new picture. Rows of different heights share one picture as a 3-slice (the left / right
caps hold the slant, the middle stretches). Drop shadows (value boxes 3.5 / 3.5 r1 45 %, the selected tab 3.8 / 4.8) are baked
shadow pictures under their plate (Roblox has no drop shadow). The slider fill is the fill picture clipped by a frame whose width
is the value, its last 21 px fading to #A6F2FF (a UIGradient). The X is SELECT A MODE's (its art is already uploaded for the live
GamemodesScreen). The trash icon is one picture.

**The square overlay** = SELECT A MODE's: a tiled ImageLabel of your ui-resources grid (−11°, TILE 0.44467) under a UIGradient
(white 0 % top-right → 30 % bottom-left), full screen, outside the board so wide screens fill.

**Behind it:** your baseplate picture is the preview's stand-in for the world. In game the live lobby (or the match) sits
behind, blurred, and the lobby HUD hides while Settings is up (D18).

### Screen tree

```
StarterGui.UI.SettingsScreen   Design = "Tabs" (new; "Final" = today's FinalSettings, kept as the rollback)
  DisplayOrder 57 (ScreenPolicy SettingsScreen, unchanged), IgnoreGuiInset, ScreenInsets DeviceSafeInsets, OpenWipe = true
  Squares        tiled ImageLabel + UIGradient (full screen)
  ServerStatus   Region · Pin · Ping · FPS · Version (the match HUD's ServerStatus module, D9)   [hidden on touch]
  Board          1149 × 820 window, AnchorPoint 0.5 / 0.5, Position 0.5 / 0.5, UIScale = min(W/1920, H/1080) (× 0.92 TV)
    TabBar       Tab1..Tab5 { Shadow, Plate (white | #0A0514 42 %), Label (navy #040A51 | white + 2/2 shadow), Pop UIScale }  LB / RB glyphs (pad)
    List         Panel (#00051B 45 %) · Viewport (ClipsDescendants) › Rows · ScrollBar (#ADACB3, only when it scrolls)
      SliderRow  Face, Rim, Title, Caption, Minus { Shape, Glyph }, Track, Fill (clip + UIGradient), Plus, ValueBox { Shadow, Box, Value }, Hit
      ToggleRow  Face, Rim, Title, Caption, Pill, Knob (pink | green gradient), Hit
      DropRow    Face, Rim, Title, Caption, Box { Shadow, Value, Arrow }, List (built on open)
      KeyRow     Face, Rim, Title, Key1, Key2, Trash, Hit
      SwatchRow  Face, Rim, Title, Swatch { Shadow, Box }, Palette (8 chips, built on open)
      Outline    3 px white (hover / pad focus: your TOGGLE MATCH INFO look)
    Divider      white 45 %, 7.7 px
    Info         Panel (#00051B 45 %) · Preview (CROSSHAIR) · Title · Underline (white 29 %) · Description
                 Foot { Lobby (match only), ResetTab (when changed) }
    Close        your pink X (SELECT A MODE's art)
    Hints        A SELECT · B BACK · X RESET TAB · Y LOBBY   [pad only]
```

### Copy fixes (your frames' placeholders)

| Placeholder | Becomes | Why |
|---|---|---|
| "85.0" / "1.2" / "0.1" / "100.0%" | 82 / 1.00 / 0.11 / 80 % (the live defaults, game units) | D7, FinalSettings D3 |
| SAFE AREA "CONTROLL[ER]" (clipped) | TV ONLY (today) · CONTROLLER · ALWAYS, each fitting its box | D8; the clip was the other game's |
| PREFERRED TEAM COLOR "DYNAMIC" | DYNAMIC · COLOR-BLIND | D20 (the live ColorblindInks) |
| DAMAGE MARKER TYPE "STATIC" | STACKED (today) · STATIC · OFF | D21 |
| KEYBINDS blank boxes (ADS, JUMP, USE ITEM) | RMB · SPACE · LMB (the live keys) | the reference drew icons there |
| USE ITEM | SHOOT | D10: the live action behind it is Fire |
| CTR | LCTRL | the live cap text |
| Info panel at open: the frame's hovered row | the tab's first row | D22 |
| Status line "Los Angeles · 62ms · 60 FPS · Version 0.41" | live region / ping / FPS / place version | D9 |
| Descriptions you didn't write (every row but 5) | short lines in the frame's voice (`SN.DESC` in the preview; the build uses FinalLayout's Desc / KeyBinds' Hint wording) | |

---

## 4. Every row → the game (source: `source/code_map.md`)

✅ live as is · ✅≈ live, the control or unit differs · 🆕 a new field + one reader · 🔧 needs a new system

### 4a. Your 28 rows

| Tab | Row | Control | Live field · range · default | Status |
|---|---|---|---|---|
| GENERAL | FIELD OF VIEW | slider − / + | `FieldOfView` 65–100 horizontal °, step 1, **82** (first person +30) | ✅≈ − / + new |
| | CONTROLLER SENSITIVITY | slider | `GamepadSensitivity` 0.20–3.00, step 0.05, **1.00** | ✅≈ |
| | CONTROLLER DEADZONE | slider | none (InputConfig LookDeadZone 0.11 constant) → new field 0–0.50, **0.11** | 🆕 InputProcessor reads it |
| | AUTO FIRE | toggle | none | 🔧 auto-trigger + semi-auto rule + device policy (D14) |
| | SCROLL WHEEL EQUIP | toggle | none (WheelCyclesSlots always on) → new boolean, **on** | 🆕 HandleWheel checks it |
| | TOGGLE MATCH INFO | toggle | none (Tab is hold-only) → new boolean, **off** | 🆕 MatchHud.boardHeld toggles |
| | SAFE AREA | dropdown | none (title-safe only on a ten-foot TV) | 🔧 one shared rule across ~7 layouts (D14) |
| VISUALS | SHADOWS | toggle | `Shadows` **on** (DisplaySettingsController) | ✅ |
| | REDUCED VIGNETTES | toggle | none → new boolean, **off** (InspectVignette, LowHealthEdge, EnemyInkBorder, ScreenFx) | 🆕 |
| | SHOW DEATH EFFECTS | toggle | none → new boolean, **on** (FXController.playDeathBurst) | 🆕 |
| | PREFERRED TEAM COLOR | dropdown | `ColorblindInks` false → DYNAMIC / COLOR-BLIND | ✅≈ dropdown new |
| | SHOW NAMETAGS | toggle | none → new boolean, **on** (EnemyBars name, overhead titles, lobby tags) | 🆕 |
| | SHOW VERIFIED BADGE | toggle | none: no badge is drawn anywhere | 🔧 the badge + a replicated preference (D14) |
| | DAMAGE MARKER TYPE | dropdown | none → enum (today the dev switches `Look` Pop / `Stack` on, for everyone) | 🆕 CombatTextScreen reads it |
| KEYBINDS | AIM DOWN SIGHTS | keys | `Zoom` RMB · pad L3 | ✅ |
| | JUMP | keys | `Jump` SPACE · pad A | ✅ |
| | USE ITEM → SHOOT | keys | `Fire` LMB · pad RT | ✅≈ (D10) |
| | INSPECT ITEM | keys | `Inspect` V · pad ▼ tap | ✅ |
| | RELOAD | keys | `Reload` R · pad X | ✅ |
| | SLIDE | keys | `Slide` C + LCTRL (main + spare) · pad LB | ✅ |
| | SLOT 1 / SLOT 2 | keys | `Slot1` 1 · pad ◀ / `Slot2` 2 · pad ▲ | ✅ |
| | (2 key boxes per row) | | `KeyBinds.MaxKeys = 2`; FinalSettings shows the main key only | ✅≈ (D25) |
| | (trash = unbind) | | `KeyBinds.Clear` clears the spare only ("MainRequired") | 🆕 (D24) |
| CROSSHAIR | COLOR | swatch + palette | `CrosshairR / G / B` 255 each (three sliders today) | ✅≈ swatch new |
| | OVERRIDE SPECIAL | toggle | none → new boolean, **off** (`CrosshairRig.styleFor` returns the default class) | 🆕 |
| | (preview box) | | `MatchHud.Screens.CrosshairPreview` | ✅ |
| AUDIO | MASTER / MUSIC / SOUND EFFECTS VOLUME | sliders | `MasterVolume` **80** · `MusicVolume` **60** · `SfxVolume` **85** (0–1, shown 0–100 %, step 5) | ✅≈ |
| | VISUALIZE SOUND EFFECTS | toggle | none: needs a sound-indicator ring | 🔧 (D14) |

Counts: ✅ 8 · ✅≈ 8 · 🆕 8 · 🔧 4. Each 🆕 field goes in `SettingsConfig.Fields` + `Types.Player` (no migration), the way
HitSounds … MatchView were added.

### 4b. KEYBINDS: the full list (18 live actions)

Your 8 rows first, then the 10 live binds your frame doesn't show, in the live order: SLOT 3 (3 · ▶), GRENADE (G · B),
MELEE (F · R3), SQUID FORM (LSHIFT + RSHIFT · LT), SPECIAL (X · Y), EMOTE (B · ▼ hold), MAP (M · VIEW), MATCH INFO (TAB),
LOBBY (L), FREE CURSOR (LALT). Live rules kept: a 5 s capture at CAS 3200, Esc cancels, reserved keys (Esc, K, F9–F12, /, \, ],
WASD, arrows) shake and keep listening, a key another action holds **moves** (that action shows its spare, or its default when
it's free again, or "—"; the D8 clash rule), saves 1 s after the last change. Pad binds are fixed glyphs; touch shows no binds.

### 4c. The live rows your frames drop, kept as extra rows (FinalSettings D12, D13)

| Tab | Kept rows (live field · default) |
|---|---|
| GENERAL | MOUSE SENSITIVITY (`MouseSensitivity` 1.00, mouse only) · TOUCH SENSITIVITY (`TouchSensitivity` 1.00, touch only) · AIM SENSITIVITY (1.00) · AIM ZOOM (`AimFovScale` 1.00) · INVERT CAMERA (off) · AIM MODE HOLD / TOGGLE (mouse only) · AIM ASSIST (on, pad / touch only) · TOGGLE SQUID (off) · CAMERA VIEW 1ST / 3RD PERSON · UI SCALE (100 %, 80–120) · PARTY INVITES EVERYONE / FRIENDS / NOBODY · AVATAR TYPE R6 / R15 (only for `CanPickR15` players) |
| VISUALS | GRAPHICS QUALITY AUTO / LOW / MEDIUM / HIGH · PARTICLES LOW / MEDIUM / HIGH (HIGH) · CAMERA SHAKE (on) · SHOW FPS (off) |
| CROSSHAIR | DOT SIZE (3) · LINE WIDTH (3) · LINE LENGTH (8) · OUTLINE (on) · OUTLINE OPACITY (80 %) |
| AUDIO | WEAPONS VOLUME (100 %) · MOVEMENT VOLUME (100 %) · UI SOUNDS (85 %) · HIT SOUNDS (on) · MUTE IN BACKGROUND (off) |
| footer | SAVE → nowhere (auto-save; D26 adds a flush on close) · RESET → RESET TAB (D12) · LOBBY → the info panel's foot (D11) · BACK → the X · the version line → the status line |

Still homeless, as before: the INKWAVE MIT notice and the texture credits (you said "Leave it for later" on 11-03).

### 4d. Plumbing that stays

K toggles it (lobby `Inkwave.Lobby` 3050; match `InkMenu.SettingsKey` 3040), pad Start/Menu opens it, the lobby gear and the
touch gear open it; `UIController:OpenMenu("Settings")` → the facade → the screen. Q / E / LB / RB change tabs (wrap), B /
Backspace close, ◀▶ adjust, the key capture is unchanged. **New:** the facade routes `Design = "Tabs"` to a new binder.

---

## 5. Motion: every tween

The pace rule: your live `SettingsMotion` numbers wherever the moment exists (D3); the top tabs, the info panel, − / +, the
dropdown and the swatch are new and use the same vocabulary (Cubic Out arrivals, Quad hovers, Back Out only for small pops).
Times in seconds; "+0.21" = delay after the moment; "50 ms apart" = stagger.

| # | Moment | What moves | TweenInfo |
|---|---|---|---|
| M1 | Open (at the SPAWN wipe's reveal) | the squares fade in | 0.15 Quad Out |
| | | the status line fades in | 0.22 Cubic Out, +0.04 |
| | | the five tabs drop in left → right: Y −26 → 0 + fade | slide 0.24 Cubic Out, fade 0.16, +0.05, 50 ms apart |
| | | the list, divider and info panels fade + UIScale 0.97 → 1 (pivot top) | fade 0.22 Cubic Out, scale 0.28 Cubic Out, +0.08 |
| | | the info header (title, underline, description) Y −10 → 0 + fade | 0.24 Cubic Out / 0.18, +0.16 |
| | | the rows drop in: Y −16 → 0 + fade | 0.24 Cubic Out / 0.17, +0.21, 40 ms apart |
| | | the X fades + pops 0.9 → 1 | 0.18 / 0.26 Back Out, +0.43 |
| | | the foot plates (when shown) and the pad hint line | 0.16 / 0.26 Back Out, +0.47 |
| | | pad: the first row takes the focus outline | 0.15 Cubic Out, +0.21 |
| M2 | Tab switch (click, Q / E, LB / RB) | plates swap white ↔ #0A0514 42 %, labels navy ↔ white | 0.23 Cubic Out |
| | | the new tab pops 1 → 1.05 → 1 | 0.30 Sine InOut |
| | | the old rows leave: Y → −12 + fade | 0.09 Quad In |
| | | the new rows rise: Y +16 → 0 + fade; the list scrolls to the top | 0.23 Cubic Out / 0.16, +0.09, 35 ms apart |
| | | the info header swaps to the tab's first row (Y +10 → 0) | out 0.09 Quad In; in 0.17 / 0.23 Cubic Out, +0.09 |
| | | CROSSHAIR's preview box fades in / out | 0.17, +0.07 |
| M3 | Hover a row (mouse) | your white 3 px outline fades in / out | 0.12 Quad Out |
| | | the info header swaps to that row | as M2's header |
| M4 | Hover a tab | UIScale 1 → 1.05 (no recolour) | 0.12 Quad Out |
| M5 | The X | hover 1.05 · press 0.94 → back · then M12 | 0.12 Quad Out · 0.07 Quad Out / 0.17 Back Out |
| M6 | Toggle | the knob slides to the other end and stretches 1.24 wide mid-way; pink ↔ green cross at the middle; the pill presses 0.94 | 0.24 Cubic Out (stretch 0.24 Sine) · press 0.07 / 0.17 Back Out |
| M7 | Slider − / + | the button presses 0.94 · the fill eases to the value · the value pops 1.12 | press 0.07 / 0.17 Back Out · fill 0.16 Cubic Out · pop 0.16 Sine |
| | Hold − / + | repeats after 0.4 s, every 0.08 s | (live Nudge) |
| | Drag the track | the fill follows the pointer (no tween), the value prints live; release pops it 1.12 | 0.16 Sine |
| M8 | Value box | the text stays centred in the box; whole-number units, no decimals unless the step has them | — |
| M9 | Dropdown | the list grows from the box (Y-scale 0.92 → 1 + fade), ▼ turns 180°, options fade in; the last rows open **upward** | 0.23 Cubic Out · options 0.16, 35 ms apart |
| | Pick | the picked option highlights, the list folds (scale 0.96 + fade), the value swaps and pops 1.08 | fold 0.11 Cubic In, +0.09 · pop 0.28 Sine |
| M10 | Rebind a key | the key sinks 4 px and rises · "PRESS A KEY" pulses 1.4× a second (5 s window) · the new key pops 1.15 | 0.07 Quad Out / 0.14 Quad Out · pop 0.26 Sine |
| | A key another action held | that row's key shakes (7 px, 3 swings) then shows its spare / default / "—" and pops | 0.30 Linear · pop 0.26 |
| | Trash (unbind) | the keys shrink away, "—" fades in | 0.12 Quad In · 0.17 |
| | Esc / B during capture | the old key comes back with a small pop | 0.20 Sine |
| M11 | Scroll (wheel, drag, pad focus) | 90 px per wheel notch; a drag follows the finger then settles; the bar follows | 0.42 Cubic Out |
| M12 | Close (X, K, Backspace, pad B) | the visible rows fold bottom-first: Y → −12 + fade · then the window fades + UIScale 1 → 0.985 · the squares and status line fade · the lobby HUD returns, the blur lifts · **no wipe** | rows 0.11 Cubic In, 22 ms apart · window 0.17 Cubic In, +0.12 · lobby 0.15 |
| M13 | COLOR swatch | a palette of 8 colours pops out under it; a pick recolours the swatch and the preview crosshair, the palette folds | pop 0.28 Back Out from 0.9 · fold 0.11 Cubic In |
| M14 | Pad focus | = your hover outline + the info header; keeps the focused row in view | 0.15 Cubic Out · scroll 0.42 |
| M15 | RESET TAB / LOBBY | pop in when usable (UIScale 0 → 1 + fade) · first press: SURE? / LEAVE? in your pink #F5017C, back after 3 s · RESET's second press: every control glides back 40 ms apart, then RESET TAB leaves | 0.28 Back Out / 0.12 · arm 0.14 Quad Out · sliders 0.38 Cubic Out · leave 0.11 Cubic In |

**Roblox shape of it:** one `SettingsTabsMotion` table (or the live `SettingsMotion` extended with the new entries) holds §5 as
data: `{ Open = { Tabs = {0.24, "Cubic", "Out", 0.05, 0.05, -26}, ... } }`, read by the binder through one helper,
`tween(obj, time, style, dir, goal, delay)`. Rows fade with the live `fadeTree` helper (each descendant's transparency, no
CanvasGroups, so text stays crisp). Pops are a UIScale with a Sine InOut there-and-back.

### 5a. Effects

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | The square overlay (your ui-resources grid) | full screen, under the window; fades with the screen | tiled ImageLabel + UIGradient (SELECT A MODE's) |
| E2 | The world behind blurs; the lobby HUD hides | lobby and match | Lighting BlurEffect (Size ≈ 12, 0.15 s, like Party Invite D20) · LobbyScreen hide |
| E3 | The SPAWN splat wipe on open | every open | `UiScreens.OpenWipe` (unchanged, Speed 3, Hold 0.1) |

**Left out on purpose:** ink splats and droplets (your 11-17 rule, D4), the tab dots and the panel grain (your copies removed
them), idle loops, shines, glows, bounces on whole panels, a typewriter in the info panel (D23).

---

## 6. Scaling: PC, console, tablet and phone

The board rule: the 1149 × 820 window is one Frame, AnchorPoint 0.5 / 0.5 at the screen centre, UIScale =
min(W / 1920, H / 1080). The squares fill the whole screen; the status line hangs from the top-right corner.

| Device | Layout | What changes |
|---|---|---|
| PC 16:9 | window ×1, centred (385.6, 130.1 on 1920 × 1080) | — |
| Ultrawide 21:9 / 4:3 | the same window, centred | the squares fill the sides |
| Console / TV (ten-foot) | window ×0.92 (title-safe) | LB / RB glyphs at the tab bar's ends; hint line under the panels (A SELECT · B BACK · X RESET TAB · Y LOBBY, the last two only when shown); the first row is focused; KEYBINDS shows the fixed pad buttons, read-only |
| Tablet (touch, ≥ 500 pt tall) | window ×min(0.96 W / 1149, 0.96 H / 820) (×1.2 on 4:3) | no KEYBINDS tab (the other 4 close up); 44 pt touch areas; the info panel shows the last tapped row; no status line |
| Phone (touch, < 500 pt tall; 844 × 390 pt) | window ×0.95; the X moves beside the tabs; the panels end 8 px above the bottom and scroll | no KEYBINDS tab; captions hide (the info panel says it); one-line titles centre in their rows; no status line |

**Phone sizes** (1 canvas px = 0.769 pt): rows 68 px = 52 pt · tabs 46 px = 35 pt (hit area 58 px = 44 pt) · titles ≥ 19.6 px = 15 pt ·
descriptions 18.2 px = 14 pt · the X 77 × 70 px = 59 × 54 pt · − / + and the trash get invisible 44 pt hit boxes · toggles: the
whole row is the hit area.

**Gamepad graph:** open → row 1 focused · ▲▼ move between rows (the first row ▲ goes to its tab) · ◀▶ step a slider or move a
dropdown's choice · A: flip a toggle, open a dropdown / palette, pick · LB / RB tabs (wrap) · B closes the dropdown / palette,
then the screen · X RESET TAB (when shown; X is RESET today) · Y LOBBY (in a match; Y was SAVE) · KEYBINDS rows can't take the
focus (pad binds are fixed). Reuses Menus' CAS 3100 actions (Back, Tabs, Adjust, Navigate) and the binder's own 3101 X / Y.

**Touch:** press on touch-down; drag a slider's fill; swipe the list (ScrollingFrame momentum, then it settles); tap a row to
select it (the outline + info), tap its control to change it.

---

## 7. Building it (when you say go)

1. **Figma: done 2026-11-18 (D19).** Each copy now has a `Board Clip`, so every group is exactly 1920 × 1080.
2. **Import** the five boards with `figma-roblox-ui-import --board` into `StarterGui.UI.Drafts.SettingsScreen_Tabs` (one
   window, five tab states; the tab pages become row templates).
3. **Binder:** a new `Menus.Screens.SettingsTabs` behind the facade (`Design = "Tabs"`), with the live FinalSettings
   (`Design = "Final"`) parked as the rollback; a `TabsLayout` model (five tabs, the 28 rows + §4b + §4c, device filters).
   SettingsInkShot (still in the place) is the closest code: top tabs, the X, the info panel (hover + focus), two key boxes.
4. **New controls:** − / + slider, dropdown (opens upward near the bottom), swatch + palette, two key boxes + trash, the info
   panel, RESET TAB, LOBBY.
5. **🆕 fields (8)** + their readers: ControllerDeadzone (InputProcessor), ScrollWheelEquip (HandleWheel), ToggleMatchInfo
   (MatchHud.boardHeld), ReducedVignettes (InspectVignette, GameplayScreen, ScreenFx), ShowDeathEffects (playDeathBurst),
   ShowNametags (EnemyBars, TitleController, LobbyWalk), DamageMarkerType (CombatTextScreen.lookOf / stackedOf),
   OverrideSpecial (CrosshairRig.styleFor); plus `KeyBinds.Clear(id, 1)` for the trash.
6. **🔧 systems (D14):** none now. AUTO FIRE, SAFE AREA, SHOW VERIFIED BADGE and VISUALIZE SOUND EFFECTS stay hidden until each
   is built (one plan each when you want them).
7. **Motion module** with §5 as data; **go live** with `roblox-ui-go-live` (swap.lua / rollback.lua, specs, playtest).
8. **Checks:** the importer's 11 sizes; Studio device emulation (phone, tablet, TV) and the pad bridge; the live player (Reduce
   Motion on there must change nothing); specs for the layout model, the binder, the clash rule with two slots, the trash, RESET
   TAB, LOBBY and every 🆕 reader.

---

## 8. Decisions (★ = recommended; **all ★ chosen and applied 2026-11-18**, §0)

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| D1 | Where the window sits (your boards differ by up to 68 px) | ★ one spot for every tab, the whole window (X included) centred: AnchorPoint 0.5 / 0.5 = (385.6, 130.1), within 9 px of your Visuals / Keybinds / Crosshair / Audio boards | General's spot (447, 100: the panels centred, the X hanging right) |
| D2 | The gap between the list and the divider | ★ General's 9 px (4 of your 5 boards) | Visuals' (touching) |
| D3 | The pace | ★ your live Settings' SettingsMotion numbers (§1): the build keeps that module | everything ≤ 0.2 s (snappier) |
| D4 | Ink on this screen | ★ none (your 11-17 NewInkShot rule); the SPAWN wipe stays (10-13) | click splats at the left end in the button's colour (11-04, switch `InkFx`) |
| D5 | Caption font (Roblox has no Inter) | ★ Builder Sans Bold, fitted to your boxes | Montserrat Bold (wider; one size smaller) |
| D6 | Info title font (Roblox has no Titan One) | ★ Luckiest Guy at your cap height (every other heading is Luckiest Guy) | FredokaOne |
| D7 | How values print | ★ game units: 82 · 1.00 · 0.11 · 80 % (your D2 of 10-15) | your frame's style: 82.0 · 1.0 · 80.0 % |
| D8 | SAFE AREA's clipped "CONTROLL" | ★ every value fits its box | keep the clip |
| D9 | The status line on Settings | ★ yes, the match HUD's ServerStatus module, PC / console (Party Invite D4) | hide it |
| D10 | USE ITEM | ★ = SHOOT (LMB / RT), GRENADE keeps its own row | USE ITEM = GRENADE (G / B) |
| D11 | LOBBY (the only way to leave a match while alive) | ★ a LOBBY plate at the info panel's foot, in matches only, LEAVE? first | a LOBBY button left of the X |
| D12 | RESET | ★ RESET TAB at the foot, hidden until the tab differs from its defaults, SURE? first (10-15 D11) | a per-row reset in the info panel (SettingsInkShot) · no reset |
| D13 | The ~30 live rows your frames drop | ★ kept as extra rows under each tab's own rows (FinalSettings D12) | drop them |
| D14 | The 🔧 rows (AUTO FIRE, SAFE AREA, SHOW VERIFIED BADGE, VISUALIZE SOUND EFFECTS) | ★ hidden until each system exists (FinalSettings D7–D10) | build all four now · show them greyed "SOON" (against your hide-until-usable rule) |
| D15 | KEYBINDS on touch | ★ no KEYBINDS tab on touch (no binds there today) | a read-only tab saying "connect a keyboard" |
| D16 | KEYBINDS on a pad | ★ the fixed pad buttons, read-only, as today | make pad binds rebindable (🔧) |
| D17 | The scroll bar | ★ only when the tab is longer than the panel | always (your Crosshair / Audio boards show one) |
| D18 | Behind Settings | ★ the live world, blurred; the lobby HUD hidden | the world sharp (your baseplate look) |
| D19 | The import board | ★ add a Board Clip to each copy first (needs your OK: a Figma edit) | import with the board taken from `Background` |
| D20 | PREFERRED TEAM COLOR options | ★ DYNAMIC · COLOR-BLIND (= the live ColorblindInks) | fixed palettes (🆕 enum + a palette remap) |
| D21 | DAMAGE MARKER TYPE options | ★ STACKED (today) · STATIC (one running total) · OFF | POP · INK · CLASSIC (the dev looks) |
| D22 | The info panel at open | ★ the tab's first row | blank until a hover |
| D23 | A typewriter in the info panel | ★ no (a calm screen) | SettingsInkShot's typewriter |
| D24 | The trash | ★ clears both keys ("—"), as your frame shows | clears only the spare (today's rule) |
| D25 | Two key boxes | ★ main + spare, as your frame shows (the data has two) | the main key only (FinalSettings) |
| D26 | Saving | ★ auto-save as today + a flush when the screen closes | auto-save only |

---

## 9. Files

- `source/` — `user_screenshot.webp` (your screenshot), `code_map.md` (every row → the live code, read-only subagent, 11-18).
- `figma/frames/board_*.png` — your five boards at 1920 × 1080 (TEMP page, deleted); `figma/look/*_2x.png` — the art at 2× with
  transparency (tabs, rows, toggles, the slider row, the dropdown, a key row, the swatch, the crosshair preview, the status line).
- `preview/` — `boards.js` (generated by `tools/make_boards.py` from `reference/settings_tabs_screen/work/spec_*.json` + the
  11-18 Figma read), `settingsnew.js` (the engine: `SN.build`, M1–M15 as calls, `SN.FX` switches, `SN.geom` per device),
  `demos.js` (the videos + stills), `pu.js` / `pu_lobby.js` / `pu.css` (today's lobby, copied from the Party Invite plan), `art/`.
- `kit/`, `tools/render_videos.sh` (`VIDEO_PORT=9235 tools/render_videos.sh`).
- `videos/` — the seven videos + posters (with the picks); `videos/v1_before_picks/` = the first round.
- `page/index.html` + `page/stills/` — the plan page.
- **Ports:** 9235 (videos) / 9236 (stills, frames, page checks); in memory `headless-chrome-ports`.
- **Figma vs preview** (`page/stills/compare_*.jpg`, each board in its own spot): mean difference 1.4–4.1 / 255; the differences
  are the swapped fonts (captions, values, descriptions, the info title), the live values and the copy fixes.
