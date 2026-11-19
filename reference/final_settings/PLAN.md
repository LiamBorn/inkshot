# FinalSettings in Roblox: look, motion and scaling plan

2026-11-02 · **BUILT + LIVE in WIP (2026-11-02)**: `StarterGui.UI.SettingsScreen` = this design (`Design = "Final"`); record `build/coordinator/CHANGES.md`, rollback `build/coordinator/rollback.lua`.

**Figma** (Splatoon UI → InkShot):
- FinalSettings `1467:618` (GENERAL)
- FinalSettings Audio `1508:44`
- FinalSettings Graphics `1508:229`
- FinalSettings Controls `1508:522`

(The new pages were rebuilt with the ★ picks; their first ids, 1489:38 / 1490:38 / 1490:228 / 1490:410, are gone.)

**The Account page is out (2 Nov, at the user's request).** The plan has four pages: GENERAL, AUDIO, GRAPHICS and CONTROLS.
- The rail has 4 tabs, from the same top and with the same spacing, and simply ends after CONTROLS.
- In Figma the Account tab is hidden (`visible = false`) on the four pages; the Account page frame `1508:941` is left alone.
- Gone with it: Profile + COPY ID, Streamer Mode, Redeem Code, Credits (and the hidden Party Invites, Public Stats, Tutorial), M16–M18, I10's redeem part and the Account part of D11 / D12.
- The videos and stills with the Account page are kept in `videos/v9_with_account/` and `page/stills_with_account/`.

**Motion reference:** the user's recording, copied to `source/motion_reference.mov` (frame sheets in `source/frames/`).

**Videos** (`videos/`, 1920 × 1080 at 30 fps, rendered from `preview/` with the real Figma art and FredokaOne, the font Fredoka becomes in Roblox):

| Video | What it shows |
|---|---|
| `tour.mp4` (14.5 s) | Lobby → gear → your SPAWN wipe → the page drops in → every tab (the selected-tab splat lands on each) → hover → BACK closes |
| `tour_halfspeed.mp4` (29.0 s) | The same tour at half speed, to study the motion |
| `controls.mp4` (22.6 s) | Slider drag, toggle (+ SHOW FPS counter), picker, the crosshair preview, a second page, SAVE toast, RESET → SURE? → defaults |
| `keys.mp4` (12.8 s) | Rebind, a key that's already used, a reserved key, scrolling the 18 binds, Aim Mode (was `keys_account.mp4`; its Account part went with the page) |
| `console.mp4` (21.4 s) | TV safe area, Start opens, focus ring, D-pad, A, ◀ ▶, LB/RB, pad binds, Y/X/B |
| `phone.mp4` (15.6 s) | Phone touch layout: tap to open, swipe to scroll, steppers, tabs, slider, tap feedback, close |
| `scaling.mp4` (17.6 s) | The same screen on PC 16:9, ultrawide 21:9, tablet 4:3, phone 19.5:9 and TV |

Every number in this plan is the value the videos use. The videos also show the ink splats (§5a, at size 0.6), the textures (§5c), the corner splats and the selected-tab splat (§5d).

## ★ picks applied (2026-11-02, later the same day)

The user said "add the recommended picks". All 22 ★ choices in §8 are now applied in Figma and in the videos. The first-round videos are kept in `videos/v1_before_picks/`.

**General** (FinalSettings `1467:618`, edited in place):
- "Breakout" → "InkShot".
- Music 60.
- Graphics Quality is now AUTO · LOW · MEDIUM · HIGH, with AUTO selected.
- The green button reads SAVE.
- The version line reads "V0 (BETA) • UNITED STATES".
- Language is **hidden** (visible = false), not deleted.

**Audio** (`1508:44`, rebuilt), 8 rows: Master 80, Music 60, Sound Effects 85, Weapons 100, Movement 100, UI Sounds 85, Hit Sounds on, Mute In Background off. Announcer is hidden.

**Graphics** (`1508:229`, rebuilt):
- Graphics Quality AUTO, Field Of View 82, Shadows on, Particles HIGH, Colorblind Inks (a toggle), UI Scale 100.
- Then a **CROSSHAIR** section: a live preview, Dot 3, Width 3, Length 8, Red / Green / Blue 255 (tinted tracks), Outline on, Outline Opacity 80.

**Controls** (`1508:522`, rebuilt):
- Sensitivity 1.00, Aim Sensitivity 1.00, Invert Camera off, Aim Mode HOLD, Aim Zoom 1.00, Toggle Squid off.
- Then a **KEY BINDS** section with all 18 shipped binds:

  | Key | Action | Key | Action |
  |---|---|---|---|
  | LMB | Shoot | C | Crouch / Slide |
  | RMB | Aim | 1 | Primary |
  | R | Reload | 2 | Secondary |
  | F | Melee | 3 | Utility |
  | G | Grenade | Q | Special |
  | V | Inspect | B | Emote |
  | LShift | Squid Form | M | Map |
  | Space | Jump | Tab | Score-Board |
  | L | Lobby | LAlt | Free Cursor |

- On a pad, the binds show the controller buttons from `InputConfig`: RT, L3, X, R3, B, D-pad ▼, LT, A, LB, D-pad ◀ ▲ ▶, Y, View.
- Aim Mode becomes Aim Assist on a pad.

**Account** (`1508:941`): **dropped from the plan on 2 Nov at the user's request** (see the top). It had 4 rows: Profile + COPY ID, Streamer Mode, Redeem Code, Credits.

**In Figma, long pages scroll:** the extra rows sit in the `Settings` group under a `List Mask` rectangle (rows below 818 px are clipped) with a `Scroll Bar`. To see them, move the rows up; the plan page shows both scrolled states.

**The preview** (`preview/settings.js` + `demos.js`) uses the same rows. It adds header rows, the live crosshair preview (it redraws from the crosshair sliders), tinted sliders, pad glyphs per bind, and binds hidden on touch.

---

## 1. What the reference recording does (measured frame by frame)

Mamba menu, 2936 × 1834 at 60 fps, 11.25 s.

| Moment | What happens | Measured |
|---|---|---|
| Click a nav tab | The old content disappears in one frame and the background colour switches in the same frame | instant |
| Settings opens | The left tabs fade in one after another, with a small slide | ~50 ms apart, ~150 ms each |
| | The dark panel fades up | ~200 ms |
| | Rows appear one by one, top to bottom | ~35–50 ms apart, ~120–170 ms each |
| | RESET / SAVE come last | the whole open takes ~0.6 s |
| Hover RESET / SAVE | The button grows and its glow brightens | ~5 %, ~100 ms |
| Leave to another tab | The panel fades out | ~100 ms |
| | The new screen's cards fade in staggered | |
| Close the menu | The menu fades out | ~150 ms |
| | The HUD panels slide back in from the screen edges | |

It never uses bounces, loops or idle motion.

## 2. Your earlier picks this plan keeps

From memory and `settings_inkshot/PLAN.md` §8:

- **10-13:** opening a menu plays the SPAWN splat wipe (`UiScreens.OpenWipe`). Closing has no wipe.
- **10-15:**
  - Opening is "a list dropdown", so the rows drop in from above.
  - No slime effects in Settings, so there are no ink drips or droplets here.
- **10-15 D2:** the game's ranges and units. Volumes 0–100 (Music default 60), Field of View 65–100°, sensitivity 0.20–3.00.
- **10-15 D11:** RESET resets the current page after a **SURE?** press.
- **10-15 D12:** the MIT notice ships (CREDITS). **Affected by the 2 Nov Account drop:** its Credits row was on the Account page, so this Settings screen no longer shows the notice. It needs another home before release. On 3 Nov the user chose to leave it for later (a Credits row at the end of GENERAL was offered), so it stays open.
- **10-15 D13:** the version line shows the country.
- **10-12:** Reduce Motion is ignored game-wide.
- **10-11:** Aim Assist never shows on PC.

**One reversal, at the user's request:** on 2026-11-02 the user asked for ink splat effects. That replaces the 10-15 "no slime effects in Settings" rule; it sits behind `InkFx` (D25). Where the new pages leave out a live setting, §8 D12 keeps it.

## 3. How it will look in Roblox

The look is the Figma pages, drawn the way the importer draws them:

- **Text:** FredokaOne at 1.155 × the Figma size. It is about 6 % wider than Fredoka Bold. The descriptions, which are SemiBold in Figma, come out a little heavier.
- **Shapes:** the rough-edged panels, tabs and buttons are uploaded pictures. Options, buttons, key caps and the code box stretch, so they use 9-slice.
- **Glows:** each green element gets its own glow picture behind it, so the glow can tween. Roblox has no drop shadows.

The videos use this look and the game's default values.

**Screen structure** (one `SettingsScreen`, built from FinalSettings with `--board`):

```
SettingsScreen (ScreenGui, DisplayOrder 57, IgnoreGuiInset, ScreenInsets = DeviceSafeInsets)
├ Background            pattern art, fills the whole screen (also outside the board on 21:9 / 4:3)
└ Board                 1920 × 1080, centred, scaled (see §6), AnchorPoint 0.5, 0.5
  ├ PatternFade         the blurred blue areas behind the panel and the tabs
  ├ Rail                4 tabs (Active art + Inactive art + Label + Arrow), the selected-tab splat, BACK
  ├ Panel               panel art, Header (Title, Subtitle, Divider)
  │ └ List              ScrollingFrame + UIListLayout (the 6 Figma rows, plus more where a page has them)
  ├ Footer              Version, RESET, SAVE, Toast
  └ FocusRing           gamepad only
```

**Copy fixes in the videos** (your Figma pages still have placeholders):

| Placeholder | Becomes | Why |
|---|---|---|
| "Breakout" | "InkShot" | The game's name |
| LOW · LOW · HIGH | AUTO · LOW · MEDIUM · HIGH | Graphics Quality defaults to Auto (D4) |
| Dropdown "LOW" | ENGLISH | |
| Green "RESET" | SAVE | Your earlier version (Group 530) had RESET / SAVE |
| "VERSION 1.0.4 • LIAM" | The live version and country line | D13 |

## 4. The pages, setting by setting

From the 2026-10-29 code mirror, `SettingsConfig.lua`.

- ✅ means a live field exists.
- 🆕 means the field is new, but it's small client work.
- 🔧 means it needs a new system.

| Page | Row | Control | Game field | Status |
|---|---|---|---|---|
| GENERAL | Music | slider 0–100 | `MusicVolume` 0.6 | ✅ |
| | Sound Effects | slider | `SfxVolume` 0.85 | ✅ |
| | Camera Shake | toggle | `CameraShake` 0–1 (OnValue 1 / OffValue 0) | ✅ (D5) |
| | Show FPS | toggle | `ShowFps` | ✅ field, 🆕 counter (nothing draws it yet; D18) |
| | Graphics Quality | picker AUTO · LOW · MEDIUM · HIGH | `GraphicsQuality` Auto | ✅ (D4) |
| | Language | dropdown | none | 🔧 hidden until a 2nd language exists (D7) |
| AUDIO | Master Volume | slider | `MasterVolume` 0.8 | ✅ |
| | Music / Sound Effects | slider | the same fields as GENERAL; both views re-sync | ✅ |
| | Announcer | slider | none (no voice bus or lines) | 🔧 hidden until voice lines exist (D8) |
| | Hit Sounds | toggle | none (the HitMarker / Headshot cues exist) | 🆕 |
| | Mute In Background | toggle | none (`WindowFocusReleased` → duck Master) | 🆕 |
| GRAPHICS | Graphics Quality | picker | `GraphicsQuality` | ✅ |
| | Field Of View | slider 65–100 | `FieldOfView` 82 (horizontal degrees) | ✅ |
| | Shadows | toggle | none (`Lighting.GlobalShadows`, client) | 🆕 |
| | Particles | picker LOW · MEDIUM · HIGH | none (it follows the quality tier today) | 🆕 (FXConfig MaxBanks override) |
| | Colorblind Inks | toggle | `ColorblindInks` (one palette) | ✅ (D6) |
| | UI Scale | slider 80–120 % | none (`UiScale` only fits the viewport) | 🆕 |
| CONTROLS | Sensitivity | slider 0.20–3.00 | `Mouse` / `Gamepad` / `TouchSensitivity`, whichever device is in use | ✅ |
| | Aim Sensitivity | slider | `AimSensitivity` | ✅ |
| | Invert Camera | toggle | `InvertY` | ✅ |
| | Aim Mode | picker HOLD · TOGGLE | `ToggleAim`, keyboard only | ✅ |
| | Aim Assist | toggle (pad only, replaces Aim Mode) | `AimAssist` | ✅ |
| | Jump / Slide (+ 16 more binds) | key cap | KeyBinds `Jump` Space, `Slide` C (spare LCtrl) | ✅ |

The ACCOUNT rows went with the page on 2 Nov, at the user's request: Profile + COPY ID (🆕), Streamer Mode (🆕), Redeem Code (🔧 CodeService), Credits (✅, the MIT notice, see §2), and the hidden Party Invites (D9), Public Stats and Tutorial (D10). The plan page's version 9 still shows the old table.

## 5. Motion: every tween

The pace is the reference's: every motion is ≤ 300 ms, and a whole open takes ~0.7 s after the wipe (D2).

All tweens are TweenService. Each line gives the time, the EasingStyle and the EasingDirection. Delays are from the start of the moment.

A row "fades" through a `fadeTree` helper, which tweens every descendant's Text / Image / Background / UIStroke transparency back to its saved value. There are no CanvasGroups, so text stays crisp and no texture memory is used.

| # | Moment | What moves | TweenInfo |
|---|---|---|---|
| M1 | **Open** (from `OnReveal`, after the SPAWN wipe) | Background on under the ink; pattern fades | — ; 0.22 s Cubic Out, delay 40 ms |
| | | Tabs 1–4: fade + X −26 px → 0 | 0.16 s / 0.24 s Cubic Out, delays 50 · 100 · 150 · 200 ms |
| | | Panel: fade + UIScale 0.97 → 1 | 0.22 s / 0.28 s Cubic Out, delay 80 ms |
| | | Header: fade + Y −10 → 0 | 0.18 s / 0.24 s Cubic Out, delay 160 ms |
| | | Rows (the list drops in): fade + Y −16 → 0 | 0.17 s / 0.24 s Cubic Out, delay 210 + 40 ms × row |
| | | BACK: fade + X −30 → 0 · Footer: fade + UIScale 0.9 → 1 | 0.26 s Cubic Out, delay 430 ms · 0.26 s Back Out, delay 470 ms |
| M2 | **Tab switch** | New tab: height 117.7 → 144.1, art cross-fade, arrow X −16 → 0; the other tabs restack | 0.23 s Cubic Out |
| | | New tab pop: UIScale 1 → 1.05 → 1 | 0.30 s sine bump |
| | | Old title and rows: fade out + Y −12 × dir | 0.09 s Quad In |
| | | New title: fade + Y 10 × dir → 0 | 0.17 / 0.23 s Cubic Out, delay 70 ms |
| | | New rows: fade + Y 16 × dir → 0; the list scrolls to the top | 0.16 / 0.23 s Cubic Out, delay 90 + 35 ms × row |
| M3 | **Hover** (mouse) | Row background #262626 → #303030 | 0.12 s Quad Out |
| | | Buttons and options: UIScale 1 → 1.05 + glow 0.6 → 0.1 transparency | 0.12 s Quad Out |
| | | Inactive tab: label #C8C8C8 → white, X +8, art lightens | 0.12 s Quad Out |
| M4 | **Press** (click, tap, A) | UIScale 1 → 0.94, then back to 1 | 0.07 s Quad Out, then 0.17 s Back Out |
| M5 | **Slider** | Knob UIScale 1 → 1.34 + green glow while hovered or held | 0.12 s |
| | | Fill follows the pointer with no tween; the value counts | — |
| | | ◀ ▶: ±5 per press (repeats after 0.4 s, every 0.08 s) | 0.16 s Cubic Out + value pop 1.12 |
| M6 | **Toggle** | Knob X + squash (X scale 1 → 1.24 → 1); pill #1A1A1A ↔ #49F365; ON/OFF cross-fade | 0.24 s Cubic Out |
| | | Turning on: glow flash ×1.4 | 0.42 s |
| M7 | **Picker** | The new pick grows 112 × 45 → 141 × 56 and turns green (art cross-fade); the old pick shrinks; neighbours re-flow every frame | 0.23 s Cubic Out |
| | | Label 17 → 26 px, #BDBDBD → white; pop 1.08 | 0.28 s bump |
| M8 | **Stepper** (touch) | Label slides ±80 % of its width with a fade; the arrows dim at the ends; nudge 0.96 | 0.24 s Cubic Out |
| M9 | **Dropdown** | The list unrolls (clip height) and opens upward when it won't fit below | 0.20 s Cubic Out |
| | | Items appear one by one as it unrolls; the highlight glides; the arrow turns 180° | 0.14 s |
| | | Pick: close, then the label swaps with a pop | 0.16 s Cubic In, then 0.24 s bump |
| M10 | **Rebind** | Key face sinks 4 px | 0.07 s, back in 0.14 s |
| | | "PRESS A KEY" + green glow pulse at 1.4 Hz until a key comes (5 s timeout, as today) | — |
| | | New key: pop 1.15 | 0.26 s bump |
| | | Key already used: the other cap shakes ±7 px three times and glows red, then shows its spare | 0.30 s / 0.60 s |
| | | Reserved key: the same shake, and it keeps listening | — |
| M11 | **Save** | Press + glow pulse | 0.52 s |
| | | Toast in the footer's empty middle: Y +24 → 0 + fade, holds 1.6 s, then fades | 0.24 s Back Out; fade 0.20 s Cubic In |
| M12 | **Reset** (D11 kept) | First press: label → SURE? + red art | 0.14 s |
| | | Second press: rows go back to their defaults 40 ms apart (sliders 0.38 s Cubic Out; toggles and pickers use M6 / M7) | — |
| | | SURE? disarms after 3 s | — |
| M13 | **Close** | Rows fold up bottom-first: fade + Y −12, 22 ms apart | 0.11 s Cubic In |
| | | Then the whole screen: fade + UIScale 1 → 0.985 (≈ 0.3 s in all; no wipe) | 0.17 s Cubic In, delay 120 ms |
| M14 | **Focus ring** (pad) | Glides to the new target (position + size) | 0.15 s Cubic Out |
| | | On open: appears on row 1 | — |
| M15 | **Scroll** | Wheel / D-pad page: CanvasPosition | 0.42–0.52 s Cubic Out |
| | | Touch: native momentum | — |
| | | Top / bottom edges fade (UIGradient) while rows are hidden there | — |

M16–M18 (Copy ID, Streamer Mode, Redeem) were Account moments; they went with the page on 2 Nov, at the user's request. The numbers stay free so M1–M15 keep theirs.

Luau shape for the helper (one module, `SettingsMotion`, holds the table above as data so every time is tuned in one place):

```lua
local TweenService = game:GetService("TweenService")
local function tween(obj, ms, style, dir, goal, delayMs)
	local t = TweenService:Create(obj, TweenInfo.new(ms / 1000, Enum.EasingStyle[style], Enum.EasingDirection[dir], 0, false, (delayMs or 0) / 1000), goal)
	t:Play()
	return t
end

-- M1 rows: the list drops in, 40 ms apart
for i, row in rows do
	local home = row.Position
	row.Position = home + UDim2.fromOffset(0, -16)
	Fade.set(row, 1)                                   -- fadeTree: every descendant transparent
	local d = 210 + 40 * (i - 1)
	tween(row, 240, "Cubic", "Out", { Position = home }, d)
	Fade.to(row, 0, 170, "Cubic", "Out", d)            -- back to each descendant's saved transparency
end
```

## 5a. Ink splat effects (added 2026-11-02 at the user's request)

**This replaces the 10-15 "no slime in Settings" rule.** The user asked for ink splats. They sit behind `InkFx` (D25), and drips stay out.

The ink is the game's own `Client.UI.InkSplat` kit (`reference/ui_motion/PLAN.md` §2.2 / §5):
- the five splat pictures and the landing presets;
- Press / Punch / Flick / Flash / Dry;
- droplets that fly out, stick and dry.

The ink runs at the user's TimeScale 4 (D23). Controls keep the fast pace of §5. The colour is the settings green #49F365, with red #FF3D5E for "no" (D24).

| # | When | The splat | Kit |
|---|---|---|---|
| I1 | Opening (after the SPAWN wipe) | Two splats land behind the panel 0.05 s apart (darker green, then green) and splash out around its rim. 0.12 s after the open, the selected-tab splat (§5d) lands on the open tab with 6 droplets and stays (2 Nov). | Flash (Panel) + Land (Stamp) |
| I2 | Tab switch | 0.04 s after the switch, the selected-tab splat (§5d) jumps to the new tab and lands there: ×1.6 → ×0.96 → ×1, turned up to 6° and settling straight, with 6 droplets. No second, transient splat (2 Nov). | Land (Stamp) + Punch |
| I3 | Button press | A burst behind the button (×0.35 → ×1, then spreads to ×1.12 and fades) with 6–8 droplets. BACK and SURE? are red. | Press / Burst |
| I4 | Hover, gamepad select | 2–3 droplets flick off | Flecks |
| I5 | Toggle on | A small burst at the knob, with 6 droplets | Burst |
| I6 | Picker / stepper | The new option lands on a splat (6 droplets); a stepper flicks 3 | Land / Flick |
| I7 | Slider release | A dot of ink under the knob, with 3 droplets | Land (Dot) |
| I8 | Rebind | The new key lands on a green splat; a taken or reserved key bursts red | Land / Burst |
| I9 | Save toast | The toast lands like a splat over a darker-then-green flash (10 droplets), then dries | Land + Flash + Dry |
| I10 | Close | Closing dries (×0.85 + fade). (Its redeem part, a red / green burst behind the code box, went with the Account page on 2 Nov.) | Dry |

Droplets follow the kit's graphics budget: 10 on High, 6 on Medium, none on Low. The plain-motion videos are kept in `videos/v2_picks_no_ink/`.

**Touch close fixed (2026-11-02):** on phone and tablet the close (M13 + I10's Dry) now fades and shrinks everything to ×0.85, the ink included, as it does on PC. Before, the preview left the BACK burst, the toast splat and their droplets over the lobby. `videos/v9_with_account/phone.mp4` still shows the old close.

**The selected-tab splat replaces I1's and I2's tab splats (2026-11-02, at the user's request).** The user added a splat on the left of the selected tab in Figma (§5d). It *is* the tab splat now:
- I1 used to land a third, transient splat under the active tab (8 droplets), and I2 one under the new tab (turned up to 24°, 8 droplets). Both held for about a second and then faded away.
- Now the one selected-tab splat lands with the kit's Stamp preset (`InkSplat.land(t, InkSplat.Presets.Stamp, sign)`) and stays there until the next switch.
- The landing runs at the ink's TimeScale 4: it slams from ×1.6 to ×0.96 in ~0.3 s and settles at ×1 by ~0.7 s.
- With `InkFx = false` it simply moves to the new tab.

**Scaled down (2026-11-02, the user: "Scale down the splat effect"):** `InkFx.Size = 0.6`.
- Every splat picture is 0.6× its earlier size.
- Droplet counts drop to about 0.8× (press 6, tab 6, toast 8, flick 2), droplets are ~0.76× as big, and they fly 0.6× as far.
- The panel flash is shaped to the panel (1.30 × its width, 1.36 × its height, no turn), so only a thin rim of lobes peeks out.
- The full-size ink videos are kept in `videos/v3_ink_full_size/`.
- **D26** splat size: ★ 0.6; alternatives 1 (full) or 0.4.

Decisions:
- **D23** ink pace: ★ TimeScale 4 for the ink only. The alternatives are 2 or 1.
- **D24** ink colour: ★ the settings green, red for "no". The alternative is the player's own ink.
- **D25** switch: ★ `InkFx = true`. `false` brings back the plain motion.

**Gooey border: tried and undone (2026-11-02).** An animated goo outline on the main panel (bulges and drips) was added at the user's request, then removed the same day when they said "undo what you just did, the border animation effect". The panel border stays still. Don't add it back unless they ask.

## 5b. Effects

These sit alongside the ink splats in §5a.

| # | Effect | Where | Roblox |
|---|---|---|---|
| E1 | **SPAWN splat wipe** (kept) | Opening, from the lobby or a match | `UiScreens.OpenWipe` as today; the stagger starts at `OnReveal` |
| E2 | **Green glow** | Active tab, ON toggles, the selected option, SAVE | A glow picture behind each one; ImageTransparency tweens on hover / press / flash |
| E3 | **Pop and squash** | Tab pop, picker pop, key-cap pop, toggle knob squash, press | UIScale tweens (sine bump) |
| E4 | **Listening pulse** | A key cap waiting for a key | Glow + "PRESS A KEY" transparency at 1.4 Hz |
| E5 | **Deny** | Key already used, reserved key | ±7 px shake (3 swings) + red glow + red description |
| E6 | **Toasts** | Save | A green banner rises in the footer's empty middle |
| E7 | **Count-ups** | Slider values | The number follows the value every frame |
| E8 | **Soft list edges** | Any page with hidden rows (Audio, Graphics, Controls; every page on a phone) | A UIGradient transparency fade on the list's top / bottom edge + a thin scroll bar |
| E9 | **Focus ring glow** | Pad | White 4 px ring + green glow, gliding |
| E10 | — | (Streamer fade on the Profile row: went with the Account page, 2 Nov) | — |
| E11 | **UI sounds** (D17) | Hover, click, toggle, slider ticks, save, deny | UI bus, short cues |

Left out on purpose:
- drips (the ink splats in §5a are in, at the user's 2026-11-02 request)
- idle loops and a moving background (the reference has none)
- bounces on whole panels

## 5c. Textures on the frames (added 2026-11-02, the user: "Within the settings add some texturing to the frames to make it look a little bit more detailed")

The user pointed at ui-resources.com for the textures and gave five references: the Store, the Mamba HUD, the Quest Giver, the Raid Shop and the Confirm box. Two halftone textures from that site remain (credits in `textures/SOURCES.md`).
- Each is white on clear and sits on top of its frame at low strength, so the colours and text don't change.
- They are on the Figma pages, in the preview (`FS.TEX`) and in every video.

| Texture | Where | Strength | From the references |
|---|---|---|---|
| Fine halftone ("Corner Halftone" by Akie) | Top-right corner of the main panel, 420 × 446, under the rows | 10 % | Confirm box corner dots |
| Bold halftone ("Halftone" by amz) | Right end of the green (open) tab, 143 × 144 | 25 % | Quest Giver name banner |

**Removed the same day, at the user's request.** Rows, buttons, fills and toggles are flat again.
1. The scratch grunge ("Remove the Grunge Texture from the settings"): 4 % panel, 5 % rows, 6 % dark tabs; 81 Figma layers.
2. The diagonal stripes ("Remove the Stripes as well"): header band, rows, dark tabs, every button, slider fills, ON toggles; 136 Figma layers plus 107 texture groups left empty.

Their prepared files stay in `textures/prepared/` and `preview/art/tex/` in case they come back. Don't re-add either unless the user asks. The videos with both are kept in `videos/v8_with_grunge/`.

Left out from the start: the Store's checkerboard (racing look).

**Figma:**
- Each page has two groups: `Panel Texture` (just above the panel, Group 529) and `Tab Texture` (on the open tab's banner).
- Each holds a `Shape` mask (a clone of the frame) and the halftone rect. Hiding them gives the flat look.
- Source images: frame "Settings Textures (ui-resources.com)" `1523:38` under the pages (the halftones plus the Map Voting splat).

**Roblox:**
- The panel and the tabs are already pictures (rough jelly edges), so the import bakes the halftone into those pictures. Nothing extra to upload.
- **Switch:** `SettingsMotion.Textures = false` gives the untextured pictures.

- **D27** textures: ★ on (the two halftones). The alternatives are stronger (×1.5), stripes or grunge back, or off.
- **Licence:** ui-resources.com states none (its Terms link is a 404). Credit amz and Akie wherever the game's credits end up (the Credits row went with the Account page on 2 Nov; see §2), and check with them before a paid release if needed.
- **Kept:** the videos without any textures are in `videos/v6_before_textures/`, the old stills in `page/stills_before_textures/`.

## 5d. Corner splats (added 2026-11-02, the user: "Add this image (… its also located in map voting) To the settings, and set it up the same way as 2, 3, and 4th image references")

**The image:** the white voter splat from MapVoting `1259:419`. In Figma it is "image 6", hash `c0c1118a…`, 1254 × 1254. A full-size copy is saved as `textures/prepared/splat_vote.png`.

**The look:** tinted the settings green `#49F365` and set round the frame like the Raid Shop, Quest Giver and Confirm references. Splats peek out from behind the panel's edges, and one sits on the border. The four corner splats are static and arrive with the panel; no new motion.

| Splat | Centre (board px) | Size | Turn | Layer |
|---|---|---|---|---|
| Top left | 520, 140 | 190 | −18° | behind the panel |
| Top right | 1640, 128 | 130 | 75° | behind the panel |
| Bottom right | 1770, 948 | 190 | 32° | behind the panel |
| Bottom left | 507, 940 | 120 | −40° | on top of the panel (over the border) |
| Selected tab (2 Nov) | the selected tab's top-left + 8, 66 (GENERAL: 24.8, 210.8) | 147 | 9° | behind the tabs, clipped to the board |

**The selected-tab splat (added 2026-11-02, at the user's request).** The user added a splat on the left of the selected tab. In Figma it is the rail splat, `Splat Rail`, which used to sit under the Account tab (90, 858, 140 px, 12°); it replaces that rail splat.
- **Where:** 147 px, Figma rotation 9° (Roblox `Rotation = -9`, CSS `rotate(-9deg)`), centre 8 px in from the tab's left edge and 66 px down from its top.
  - It sits behind the tabs, so only its left end shows: a splash at the green tab's left edge.
  - It reaches past the board's left edge (to x −49), and Figma's `Board Clip` mask cuts it there. The preview clips it to the board the same way, so it shows the same on 21:9 and on a TV.
- **Motion:** it follows its tab as the rail restacks (M2). On a tab switch it jumps to the new tab and lands there (§5a I2: the kit's Stamp preset + 6 droplets, 0.04 s after the switch). On open it lands on the open tab (§5a I1) and stays.
- **Numbers:** `SettingsMotion.T.SelectedSplat = { Size = 147, Rotation = -9, OffsetX = 8, OffsetY = 66, Drops = 6, Delay = 0.04 }` (the lead's table).

Rules and layers:
- The four corner splats stay inside the 1920 × 1080 board, so the group size, the import's `--board` scale and the exports don't change. A first try spilled past the board's right edge and grew the group to 2116 px; it was moved back in. The selected-tab splat is the one exception, and the `Board Clip` keeps the group at the board's size.
- **Figma:** each splat is a group: a `Splat Shape` image rect set as an alpha mask, over an `Ink` rect in #49F365 (recolour = change the Ink fill).
  - `Splats Behind` sits between `Group 532` and `Group 529` (the panel).
  - `Splats On Border` sits just above the panel.
  - `Splats Rail` sits in SideBar, above `Pattern Fade (Tabs)` and under the tabs. It holds `Board Clip` (a 440 × 1080 mask) and `Splat Rail`, the selected-tab splat (on General `1467:618` it sits on the GENERAL tab).
  - The swatch is in the texture frame `1523:38`.
- **Roblox:** one ImageLabel per splat, reusing the image MapVotingScreen already uploads, with ImageColor3 #49F365, a Rotation and a ZIndex one under (or over) the panel. The selected-tab splat is `Rail.SelectedSplat`, under the tabs; the screen moves it and the ink lands it. `SettingsMotion.CornerSplats = false` removes them.
- **Preview:** `inkSplat()` in preview/settings.js (switch `FS.SPLATS.on`, CSS `.fs-splat` masks art/tex/splat_vote.png). On touch layouts the positions follow the panel corners. The selected-tab splat is `SEL` in the rail code: placed every frame from its tab, landed by `landSel()`.
- **Kept:** videos and stills before the selected-tab splat (and with the Account page) in `videos/v9_with_account/` and `page/stills_with_account/`.
- **D28** corner splats: ★ on (four round the panel + the selected-tab splat). The alternatives are the team's ink colour, corners only (three), or off.
- **Kept:** videos before the splats in `videos/v7_before_splats/`, stills in `page/stills_before_splats/`.

## 6. Scaling: PC, console, tablet and phone

**One rule for the board** (the importer's `--board`):
- Scale = min(W / 1920, H / 1080), centred, AnchorPoint 0.5 / 0.5, DeviceSafeInsets.
- The Background fills the whole screen, so 21:9 and 4:3 never show bars.

| Device | Layout | What changes |
|---|---|---|
| **PC 16:9** | Board at 100 % (1080p) | Mouse hover (M3); wheel scroll; Q / E for tabs; Backspace for BACK (Esc opens Roblox's menu); Enter selects |
| **Ultrawide 21:9** | Board centred | The background fills the sides; nothing stretches |
| **Console / TV** (`GuiService:IsTenFootInterface()`) | Board × **0.92**, so every element sits inside the TV's title-safe area | Glyphs: LB / RB on the rail, B on BACK, X on RESET, Y on SAVE<br>Pad binds show fixed button glyphs<br>Aim Assist replaces Aim Mode<br>On TV, descriptions go 15 → 18 px and subtitles 17 → 20 px (D14) |
| **Tablet** (touch, ≥ 500 pt tall) | Touch layout, canvas height 800 px | Rail 290 px; all six rows fit; pickers become ◀ ▶ steppers; the footer and BACK stay put |
| **Phone** (touch, < 500 pt tall) | Touch layout, canvas height 507 px (×1.75 on an 844 × 390 pt phone) | Rail 208 px starts below the Roblox top bar; rows 72 px ≈ 55 pt; the list scrolls with faded edges; steppers; no subtitle or version line<br>Smallest text: descriptions 18 px ≈ 14 pt; tab labels ≈ 18 pt<br>Below 1000 px of canvas width (iPhone SE class), descriptions hide and only titles show |

**Gamepad graph:**
- The screen opens with row 1 focused.
- ▲ / ▼ move between rows. ▼ from the last row goes to RESET / SAVE.
- ◀ / ▶ change the focused row's control: slider ±5, picker / stepper ±1, toggle flips.
- A presses: toggle, button, dropdown open / pick.
- LB / RB change page; the focus lands on that page's row 1.
- Y saves, X resets (then SURE?), B closes (or closes an open dropdown first).
- Pad key rows are read-only.
- Today's `Menus` already binds Back, Q / E / LB / RB, ← / → adjust and ↑ / ↓ / Enter at CAS 3100, so the graph re-uses them.

**Touch:**
- Each control's hit area is the whole row, at least 44 pt.
- Press feedback (M4) starts on touch-down.
- Sliders drag from anywhere on the track.
- Key binds are hidden on touch (D15).

## 7. Building it (when you say go)

1. **Import** FinalSettings `1467:618` with `figma-roblox-ui-import --board` into `Drafts.SettingsScreen_Final`. Take the row prototypes from it plus Controls `1508:522` (key cap). Export each green glow as its own picture. (Account `1508:941` is not imported: the page was dropped on 2 Nov.)
2. **Binder.** New `Menus.Screens.SettingsFinal` behind the facade (`Design = "Final"`). It builds rows at bind time from a `FinalLayout` tab list, the same way `SettingsInkShot` does, and binds every row through `SettingsBinding`. Today's InkShot screen stays as the rollback (`Design = "InkShot"`).
3. **Motion.** `SettingsMotion` (§5) and `Fade` (fadeTree). Nothing runs while the screen is idle.
4. **New small systems** (§4 🆕):
   - Show FPS counter
   - Hit Sounds toggle (UI-bus cues)
   - Mute in background
   - Shadows
   - Particles override
   - UI Scale (a UIScale on every HUD / menu ScreenGui)
5. **New systems with server work** (§4 🔧, D7–D8): none now; Language and Announcer stay hidden until their system exists. (Streamer Mode and Redeem Codes went with the Account page on 2 Nov.)
6. **Go live** with `roblox-ui-go-live`: swap.lua / rollback.lua, specs, playtest, CHANGES.md.
7. **Checks:**
   - The import's 11 screen sizes.
   - Studio device emulation: iPhone 14, iPhone SE, iPad, 1080p, 21:9.
   - Studio gamepad emulation.
   - Your Player (Reduce Motion is on there and must not change anything).
   - Specs:
     - every row type binds and round-trips
     - focus graph
     - a key that's already used / a reserved key
     - SURE? timing
     - each tab's defaults

## 8. Decisions (★ = recommended; the videos show the ★ choices)

| # | Question | ★ Recommendation | Other options |
|---|---|---|---|
| D1 | How does it open? | ★ Your SPAWN wipe, then the reference stagger with the rows dropping in (≈ 0.7 s after the reveal) | `OpenWipe.Style = "Reveal"` (0.9 s wipe) · no wipe, stagger only (like the reference) |
| D2 | Motion pace | ★ The reference pace (≤ 300 ms each) | InkSplat `TimeScale 4` (your 10-09 quarter speed, meant for splats) |
| D3 | Units | ★ The game's units (your D2): 0–100, 65–100°, 0.20–3.00. The Figma pages show placeholder numbers | Map everything to 0–100 |
| D4 | Graphics Quality options | ★ AUTO + LOW / MEDIUM / HIGH (Auto is the default) | 3 options, with Auto hidden |
| D5 | Camera Shake | ★ Toggle (on = 1, off = 0) | A 0–100 slider (the field already is one) |
| D6 | Colorblind | ★ Toggle (one palette exists) | A dropdown with new palettes (new art) |
| D7 | Language row | ★ Hidden until a second language exists | Show ENGLISH only |
| D8 | Announcer row | ★ Hidden until voice lines exist | Show now (does nothing) |
| D9 | Party Invites row | Moot since 2 Nov: the row was on the Account page, which the user dropped | — |
| D10 | Tutorial row | Moot since 2 Nov: the row was on the Account page, which the user dropped | — |
| D11 | Account systems | Dropped with the Account page on 2 Nov, at the user's request (it was ★ Streamer Mode and Redeem Codes now, a COPY ID box, Public Stats later) | — |
| D12 | Live settings the new pages leave out | ★ Keep them as extra rows under the first six on the matching page (lists scroll): AUDIO + Weapons / Movement / UI volumes · CONTROLS + Aim Zoom, Toggle Squid, Aim Assist (pad / touch) and all 18 binds · GRAPHICS + a CROSSHAIR section (8 rows + a live preview row). (Its ACCOUNT + CREDITS part went with the page on 2 Nov; see §2 for the MIT notice.) | A 5th CROSSHAIR tab |
| D13 | Phone layout | ★ Touch layout (§6) | The plain scaled board (text ≈ 9 pt) |
| D14 | Console | ★ 92 % board, glyphs, focus ring, bigger descriptions on TV | 100 % board (BACK sits outside the safe area) |
| D15 | Binds on pad / touch | ★ Pad shows fixed glyphs; touch hides binds | Add EDIT TOUCH BUTTONS later |
| D16 | Saving | ★ Keep today's auto-save (1 s debounce); SAVE confirms with the toast | Explicit save + "Discard changes?" on BACK |
| D17 | UI sounds | ★ On the UI bus: hover tick (30 %), click, toggle on/off, a slider tick every 5, save chime, deny buzz | Silent |
| D18 | Show FPS | ★ Build the counter: top-left, under the Roblox top bar | Remove the row |
| D19 | Toast placement | ★ The footer's empty middle (it covers no row) | Above the panel |
| D20 | Close | ★ Fold + fade in 0.3 s, no wipe (your rule) | Fade only |
| D21 | Focus ring look | ★ White 4 px + green glow | Green ring |
| D22 | Copy fixes | ★ The five in §3 | Keep the Figma text |

## 9. Files

| Path | What it is |
|---|---|
| `source/motion_reference.mov`, `source/frames/*.jpg` | Your recording and its frame sheets (open, rows, tabs, close, hover) |
| `preview/` | The preview engine: `settings.js` (UI + motions), `demos.js` (the videos), `art/` (exported Figma art), `record.html` |
| `kit/` | Clock / tween / cursor kit (from lobby_minimal), recorder (port 9321 / 9322), `mp4` encoder |
| `tools/render_videos.sh` | Re-renders every video; `tools/grid.sh` tiles stills |
| `videos/*.mp4` + a poster `.jpg` each | The videos |
| `videos/v9_with_account/`, `page/stills_with_account/` | The videos and stills from before the 2 Nov Account drop and the selected-tab splat |
