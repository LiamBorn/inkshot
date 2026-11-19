# FinalSettings ink: SettingsInk (fs-ink session)

2026-11-02 · WIP place · owner: the ink session of the FinalSettings build (lead: SettingsPlan). Contract: `../CONTRACT.md` §4.4.

The ink is the plan's I1–I10 (PLAN.md §5a) without the Account parts. It is built on `Client.UI.InkSplat`, and its numbers are the preview's `makeFx` (`preview/settings.js`, the videos the user approved).

## Scripts

Both are new; I changed no existing script.

| Script | Before | After | Local copy |
|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model.SettingsInk` (ModuleScript) | did not exist | checksum **1359466778**, 37 441 bytes (v2) | `SettingsInk.lua` |
| `ServerStorage.Tests.Menus.SettingsInk.spec` (ModuleScript) | did not exist | checksum **2048213854**, 26 530 bytes (v2) | `SettingsInk.spec.lua` |

How they were pushed:
- Each script was created as a placeholder with `multi_edit`. The spec was created as `SettingsInk_spec`, then renamed.
- The full source then went up through the push recipe: `python3 -m http.server 8954` → GetAsync → checksum → `ScriptEditorService:UpdateSourceAsync`.
- Each later push first checked that Studio still held my previous checksum.

Push history:

| Script | Checksum | Why |
|---|---|---|
| Module | 3862361268 | v1 |
| Module | 1359466778 | v2, see below |
| Spec | 2918691295 | v1 |
| Spec | 3371070213 | float-only expectations fixed |
| Spec | 3892601375 | v2 tests |
| Spec | 2048213854 | one more float-only expectation fixed |

## v2, the same evening (after the lead's and fs-screen's messages)

- **The lead's selected-tab call works as written.** `ink:Land(SelectedSplat, color, { Preset = "Stamp", Drops = 6 })`, with no `Self`, now lands the template's `SelectedSplat` itself. The rule is keyed on CONTRACT §3's name, `SettingsInk.SelectedName`.
  - `Self = false` opts out; `Self = true` does the same for any target.
  - `Drops = 6` throws 5 at the 0.6 knob. The preview's `landSel` passes 8, which throws 6.
- **`Step(now)` returns whether anything is live** (fs-screen asked).
- **Timing follows the screen's clock** (fs-screen asked: "time everything from the `now` you get"). With no `Clock` option, a moment is timed on the `now` Step last got, run on in real time between frames.
  - Before the first Step, os.clock is used.
  - So a screen clock that is frozen (previews) or offset still lines up.
  - `Clock = function() return now end` remains the exact form.
- **`Close(seconds?)` leaves nothing on screen once the screen's close ends** (the lead's note).
  - Every splat, droplet (in flight or sitting) and toast dries on the kit's Dry curve, sped up to finish within `seconds`. The default is M13's close, `SettingsMotion.T.Close.Screen` Delay + Time = 0.29 s.
  - A landing target is put back at rest by then too.
  - It never dries slower than the kit's 0.64 s.
- **`Spray(at, n?, color?, opts?)` throws droplets only**, like the preview's `spray`. It works from a GuiObject (0.7 × its rest size out) or from a point with `opts.Radius`, and Close dries them like every other droplet. This is for a screen that poses the selected splat itself; a raw `InkSplat.Spray` uses the kit's default 12–26 px droplets and Close can't reach it.
- **`Toast(toast, hold?, { Move = false })` lays only the ink.** It lands behind the toast at its rest size (measured without the UIScale the toast wears), holds for `hold`, then dries. This is for fs-screen, which moves the toast itself. The default (Move on) still does the preview's toast motion.

Read, not changed: `Client.UI.InkSplat` (checksum 477999377, 446 lines) and `Menus.Model.SettingsMotion` (the lead's).

Checksum = `(h*31+byte) mod 2^32`.

## Spec

`RunDetailed({ Filter = "SettingsInk" })` through FreshRequire: **43 passed, 0 failed, 0 skipped** (v2, 8.3 s; v1 was 39 / 0 / 0).

v2 adds four tests:
- the lead's call on SelectedSplat, and `Self = false`;
- the clock taken from Step;
- Spray from a GuiObject and from a point;
- Toast `{ Move = false }`.

The Close test now checks that everything is gone within 0.29 s, with Step returning false.

The first run had 35 passed and 4 failed, all in the spec's own expectations:
- `ImageTransparency` stores 0.2 as a float32, so it reads back as 0.20000000298. The spec now compares against the authored value read back from Studio.
- In the Size-scaling fallback, offsets are whole pixels.

What the spec covers:
- **Set-up:** the kit's speed (TimeScale 4), the colours and the 0.6 knob.
- **Idle:** nothing is made and nothing is busy while idle; a zero-size target gets no ink.
- **Press:** where the burst sits (in the target's parent, one ZIndex under it), its size and its curve. Droplets: 6 of 7 on High, 4 on Medium, none on Low or with reduced motion. Pooled droplets rest at transparency 1.
- **Land:** the Splat curve from ×0.2, one overshoot, Hold / Fade in kit seconds, and droplets 0.04 kit s late.
- **Behind:** the GuiObject it names, `false` for the overlay, `true` for the target. A splat climbs out of a UIListLayout or a ScrollingFrame. The Stamp and Panel presets each start from their own start size.
- **OpenFlash:** the 1.30 × 1.36 fit, dark under green, 0.05 kit s apart, 0.06 s in, turned 0° / 180° only.
- **Self landing:**
  - Stamp ×1.6 → ×0.96 → ×1, with a 6° turn-in. It throws 6 of 8 droplets.
  - No second picture is made, and the target's own UIScale, Rotation and Size come back exactly.
  - It waits in its start pose through a Delay, and a restart works.
- **Flick and Dot:** Flick throws droplets only; Dot starts from ×0, sits over the pill and under the knob.
- **Pixel:** the option reaches the droplets.
- **Toast:**
  - It shows, lands from ×0.2 tilted −8°, fades in over 0.06 s, holds, dries in 0.16 s and hides. Its transparencies come back exactly.
  - Its flash ink holds while it shows, then dries with it.
  - A second toast restarts it.
- **Close:** everything dries (×0.85 while it fades); a landing target keeps landing.
- **Clear and Destroy:** both put the board back; Destroy also drops the pool, and a destroyed ink does nothing.

## API (final)

```lua
local SettingsInk = require(Menus.Model.SettingsInk)
local layer = SettingsInk.layer(screenGuiOrFrame, 100)  -- InkSplat.layer(parent, "SettingsInk", z): the droplet overlay
local ink = SettingsInk.new(layer, {
	Size = 0.6,               -- default SettingsInk.Size (D26)
	Tier = function() return "High" end,  -- optional: "Low" | "Medium" | "High"; default = the kit's tier (InkSplat.dropletCount)
	Reduced = nil,            -- Reduce Motion is ignored game-wide: leave nil
	Pixel = function() return boardPxPerDesignPx end,  -- optional: droplet size on touch layouts (default layer height / 1080)
	Clock = nil,              -- default: the `now` Step last got, run on in real time; or the screen's own clock function
})
ink:Press(target, color?, drops? = 7, size? = 1.5)        -- I3 / I5 / I8 deny
ink:Land(target, color?, { Preset, Size, SizeH, Fit, Flash, Hold, Fade, Drops, Behind, Delay, Self })  -- I6 / I8
ink:Land(SelectedSplat, color?, { Preset = "Stamp", Drops = 8, Delay = 0.04 })  -- I2 (I1: Delay 0.12): lands itself
ink:Spray(GuiObject | Vector2, n? = 8, color?, { Radius?, Delay? }?)  -- droplets only (the preview's spray)
ink:Flick(target, color?, n? = 3)                         -- I4
ink:Dot(knob, color?, n? = 3)                             -- I7
ink:Toast(toastGui, hold? = SettingsMotion.T.Save.ToastHold, { Move = false }?)  -- I9 (Move = false: ink only)
ink:OpenFlash(panel, delay? = 0.06)                       -- I1: call it at M1's start (the 0.06 s is built in)
ink:Close(seconds? = M13's 0.29 s)                        -- I10: everything gone within `seconds`
ink:Step(now?) -> busy   ink:IsBusy()   ink:Count()   ink:Inspect()   ink:Clear()   ink:Destroy()
SettingsInk.Colors.Green / .Dark / .Red                   -- SettingsMotion.C's #49F365 / #1F9C3C / #FF3D5E
```

Land options:

| Option | Meaning | Default |
|---|---|---|
| `Preset` | `"Splat"`, `"Panel"`, `"Stamp"`, `"Dot"` or an `InkSplat.Presets` table | `"Splat"` (`"Stamp"` with `Self`) |
| `Size` | × the target's longer side × the knob | 1.4 |
| `Fit` + `SizeH` | fit the splat to the target's own width × height (Size × W, SizeH × H), with no knob and a 0° / 180° turn only | off |
| `Flash` | a darker splat first, then the colour 0.05 kit s later at ×0.97 over it | off |
| `Hold` / `Fade` | kit seconds it sits once at rest, then kit seconds to fade (alpha 1 − v²) | 0.3 / 0.35 |
| `Drops` | the preview's full-size count; the knob throws round(n × 0.8), the tier trims that | none |
| `Behind` | the GuiObject it draws just under; `false` = over everything, in the overlay; `true` = the target | the target |
| `Delay` | real seconds before it starts | 0 |
| `Self` | the target itself lands; no new picture | off |

The preview's call sites, for the rows and screen sessions:

| Moment | Call |
|---|---|
| SAVE press | `Press(save, Green, 8)` |
| RESET press | `Press(reset)` |
| SURE? arm | `Press(reset, Red, 6)` |
| BACK press | `Press(back, Red, 7)` |
| Button tap | `Press(g, Green, 7)` |
| Hover | `Flick(save)`, `Flick(reset)`, `Flick(back, Red)`, `Flick(tab)` |
| Toggle on (130 ms after the flip) | `Press(knob, Green, 6, 2.0)` |
| Picker (60 ms after select) | `Land(option, Green, { Size = 1.45, Hold = 0.12, Fade = 0.3, Drops = 6 })` |
| Stepper | `Flick(g, Green, 3)` |
| Slider release | `Dot(knob, Green, 3)` |
| New key | `Land(cap, Green, { Size = 1.5, Hold = 0.12, Fade = 0.3, Drops = 6 })` |
| Key taken or reserved | `Press(cap, Red, 5, 1.3)` |

## How it works, and the decisions made

1. **Splats draw just behind what they react to**, as in the preview, where splats are inserted before their target. Each moment gets a non-Archivable holder Frame:
   - It sits in the target's parent, or `Behind`'s parent, at ZIndex − 1. It is sized and placed in scale units, so it stays right under any UIScale (the console board's ×0.92, M1's panel scale).
   - With the importer's numbering (ZIndex 1, 2, 3… per sibling) the holder ties with the sibling just below the target. Studio draws the later child on top, measured in Studio on 2026-11-02, so the holder lands between the two.
   - It climbs out of auto-layout parents (UIGridStyleLayout) and ScrollingFrames, which would move or clip it.
   - Droplets fly over everything in the overlay layer (`InkSplat.layer`).
   - An overlay-only design would cover the buttons' labels with 90 % ink for over a second, so the overlay is only for droplets and `Behind = false`.
2. **Droplets run on the kit's pure curves** (`InkSplat.drops` / `drop` / `dropEnd`) with SettingsInk's own small pool, instead of `Spray.Launch`.
   - `Spray.Launch` always applies the kit's global tier, so `opts.Tier` could only be honoured by calling `InkSplat.Configure`, which is shared by every screen.
   - Droplets also use scale units in the layer.
   - Counts follow the kit's rule: High all, Medium 60 %, Low none. Without a Tier source, `InkSplat.dropletCount` decides.
   - The preview's droplet numbers are passed in: start 0.9 r, distance 0.15–0.6 r, size 10 × (0.4 + 0.6 × knob) × 0.6–1.4, 0.25 s in the air plus 0.35–0.55 s sitting (Hold 0.6), a 0.3 dry, drag 14, gravity 14.
3. **The selected-tab splat lands itself** (CONTRACT §0, the preview's `landSel`): `Land(..., { Self = true })`.
   - It uses a UIScale named `InkLand` (or the Size, if the target already wears another UIScale) plus a Rotation offset. It never fades.
   - It takes its start pose (×1.6, turned) at once, waits there through a Delay, and is put back exactly when it rests.
   - Position stays the screen's, so the splat can ride its tab through the restack.
   - Droplets come from 0.7 × its size, 0.04 kit s late, as the preview's spray does.
4. **The toast's ink dries with the toast. This is the one deviation from the preview.**
   - The preview lands the toast's splat with `hold: hold - 0.2`, real seconds put into a kit-second option. So the splat holds 1.4 kit s (5.6 s).
   - In `videos/controls.mp4` the green blob stays in the footer from about 20.0 s to past the end (22.6 s), after the toast has gone at about 19.9 s.
   - The plan says the toast "then dries", so SettingsInk holds the ink while the toast shows and dries it with the kit's Dry when the toast dries.
   - If the user wants the video's lingering stain, change the `Hold = math.huge` line in `Ink.Toast` to `1.4`.
5. **The toast's own motion is the preview's:**
   - It lands with the Splat scale curve over 0.92 s, tilted −8° and turning in, and fades in over 0.06 s.
   - It holds `hold` real seconds, then dries in 0.16 s: the kit's Dry curve at 1×, the controls' pace, not the ink's 0.64 s.
   - Toast shows it (`Visible = true`), fades it by its own captured transparencies (taken when no toast is running), and hides it again with those values written back.
6. **Counts are the preview's full-size ones.** The 0.6 knob throws round(n × (0.5 + 0.5 × 0.6)), with a minimum of 2.
   - So I2's "6 droplets" is `Drops = 8`, the preview's `landSel` value.
   - `SettingsMotion.T.SelectedSplat.Drops = 6` would throw 5. The lead may want it at 8.
7. **Close, Clear and Destroy:**
   - Close dries every splat, droplet and the toast from now on. Self landings carry on, because they are part of the screen, which fades.
   - Finished splats are destroyed and pooled droplets rest at transparency 1, so neither `UiScreens.Transitions` nor `Fade.capture` records one. The screen should still call `Clear()` once its hide ends.
8. **Nothing runs while idle.** There are no connections. `Step` returns at once when nothing is live, so the screen calls it from its own Step, last, after its fades.

## Preview (Edit mode)

`preview_ink.lua` must be pasted inline, because a GetAsync + loadstring driver was refused by the auto-mode classifier before. It:
- builds a code-made stand-in of the board (CONTRACT §3 names; the import's template was not in yet) in the non-Archivable `StarterGui.InkPreview`, at DisplayOrder 10000;
- binds a SettingsInk to a fake clock;
- leaves `_G.InkPreview.run(name)` / `.cleanup()`.

Each still is `run(name)` followed by `screen_capture`. The folder was deleted afterwards; the board was 1138 × 640 in a 1464 × 640 viewport.

Stills are in `stills/`, with `stills/sheet.jpg` tiling all of them:

| Still | What it shows |
|---|---|
| `I1a_open_0.5s` | The panel flash lands (dark then green lobes round the rim); the selected-tab splat stamps on GENERAL with 6 droplets |
| `I1b_open_1.9s` | Both at rest and holding |
| `I2_tab_switch_0.3s` | The splat jumped to AUDIO, mid-stamp, droplets flying |
| `I3_presses_0.35s` | SAVE green, RESET (SURE?) red and BACK red bursts behind the buttons |
| `I4_hover_flicks_0.3s` | Two droplets per hover. On SAVE and BACK they land on same-coloured art, as in the preview |
| `I5-I8_rows_0.45s` | The toggle burst at the knob, the picker splat behind MEDIUM, the slider dot, and the new-key splat behind the cap |
| `I8_deny_0.35s` | A red burst behind the keycap |
| `I9a_toast_0.35s` / `I9b_toast_1.3s` | The toast landing tilted over its dark-then-green flash, then at rest over its ink |
| `I10a_before_close_0.6s` / `I10b_close_drying_0.32s` | The same ink before Close, then 0.32 s into the Dry |

A peer's non-Archivable `StarterGui._lhp_mb_strokeprobe` (DisplayOrder 1000) drew over the first capture. It was left alone; the preview now sits above it.

## Still owed

- **The real template:** a look at the ink on `Drafts.SettingsScreen_Final` once the import lands. The screen session's Edit-mode previews will show it in place; the stills above use a stand-in board.
- **The lead:** the full suite and the live playtests (PC, phone emulation, gamepad emulation).
- **Not checked live:** how the ink sits through a real UiScreens fade.
