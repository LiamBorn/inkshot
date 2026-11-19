# FinalSettings build: rows session (fs-rows)

2026-11-02. The row controls of the FinalSettings screen, per `../CONTRACT.md` §4.3. PLAN §5 / §5a / §5b, with the preview's `slider` / `toggle` / `picker` / `stepper` / `keycap` / `buildRow` (`preview/settings.js`) as the exact spec.

## Pushed (both new; no existing script was touched)

| Script | Bytes | Checksum `(h*31+byte) mod 2^32` | Local copy |
|---|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model.FinalRows` (ModuleScript) | 111449 | **1281944763** | `FinalRows.lua` |
| `ServerStorage.Tests.Menus.FinalRows.spec` (ModuleScript) | 45270 | **689846940** | `FinalRows.spec.lua` |

Push history (each step checked the previous checksum first):
- FinalRows: 2575096550 → 35202953 → 1171874914 → 3334012640 → 2527340387 → 2698239181 → 130023512 → 745245080 → 1281944763.
- The spec was created as `FinalRowsSpecNew` with multi_edit, filled with UpdateSourceAsync, then renamed to `FinalRows.spec`: 780338249 → 1689283324 → 4168987299 → 194090692 → 1213073730 → 1068845586 → 2813016432 → 689846940.

**Spec:** `RunDetailed({ Filter = "FinalRows" })` → **41 passed, 0 failed, 0 skipped**. It includes a section that builds every kind from the imported `Drafts.SettingsScreen_Final` prototypes (board and phone). When that template is missing, the section skips itself.

fs-screen's spec with this module: `RunDetailed({ Filter = "SettingsFinal" })` → 34 passed, 0 failed.

The last run took about 22 s per filter; Studio was probably throttled after a peer's playtest. Before that it was 3 s and 7 s.

**Fourth pass, 2 Nov: UiScale's FitLine (fs-screen's heads-up from the lead's live playtest).**
- **The watcher:** in a live client, UiScale.Attach re-fits every imported FitLine TextLabel from its "BaseSize" attribute whenever the label's parent resizes.
- **When it resets Size:** only when the label needs or drops a "BigText" UIScale (text over 100 px). Row text stays far below that (a 4K board draws titles at ~55 px), so nothing snapped back in practice.
- **Closed anyway, because a reset would use a stale BaseSize:**
  - ON / OFF labels moved into the toggle's press holder carry a BaseSize relative to the row;
  - phone and tablet re-layouts;
  - picker labels growing 17 → 26.
- **The fix:**
  - `place()` writes every FitLine label's size into its BaseSize too, then calls `UiScale.FitLine(label)` (Client.UI.UiScale, the game's pattern);
  - FitLine owns the Size from there;
  - the rows' own UIScale lookup never takes UiScale's "BigText".
- **The spec:** every FitLine label keeps BaseSize = Size on phone rows and on board rows mid-motion.
- **Push timing:** pushed 2026-11-02 at about 03:18–03:20 UTC, right after the LobbyHUD `.playtest_lock` was released at 03:17:50 UTC (Studio in Edit, checked).
  - The lead's `.push_lock` rule reached me after the push. It touched only FinalRows and FinalRows.spec, each after checking its old checksum (745245080 → 1281944763, 2813016432 → 689846940).
  - It overlapped fs-screen's `.push_lock` window (taken 03:18:12 UTC for its SettingsFinal push). The files are different, so there was no clash, but the SettingsFinal 34 / 0 above may have run against either version of SettingsFinal. The lead reruns everything.
  - No Studio call since; no lock held.

**Third pass, 2 Nov: the screen's text rules.** SettingsFinal passes `ctx.HideDesc` (canvas < 1000 px) and `ctx.TenFoot` (TV) but doesn't apply them itself (its stand-in rows did), so the rows now do (PLAN §6, D14):
- **HideDesc:** the description is hidden and the title is centred in the row.
- **TenFoot:** the description grows 15 → 18 px (box ×1.2, top kept).

**The new settings stick (the lead's check, 2 Nov):** fs-systems added SettingsConfig fields and SettingsLayout rows for all five:
- HitSounds / MuteInBackground / Shadows: Toggle;
- Particles: Choice;
- UiScale: Slider, Percent, 0.8–1.2, step 0.05.

The spec section "the new settings" drives them through FinalRows + SettingsBinding, and every value sticks (no refused write, no revert):
- the HitSounds toggle goes true → false;
- the UiScale slider goes 100 → 105 % and stops at 120 %;
- Shadows goes off and Mute In Background goes on;
- the Particles picker goes HIGH → LOW.

The SettingsLayout gap noted below is closed. The port-8953 file server is stopped.

**Edit-mode captures** of rows built from the imported prototypes:
- `captures/rows_template_1.jpg` and `_2.jpg` (board):
  - sliders (one hovered, one tinted);
  - toggles OFF, ON + hover, and mid-flip;
  - pickers at rest and mid-pick;
  - the touch stepper;
  - the header rule;
  - key caps (rest, listening, deny, pad A / ◀ / RT / —);
  - the drawn crosshair.
- `captures/rows_template_phone.jpg`: the phone layout (row 729 wide, 72 tall) with sliders (Decimal2, tinted, Opacity), toggles, the stepper, the header and the 120-tall preview.

## Second pass, 2026-11-02: fitting the screen's ctx (fs-screen's calling convention) and the final template

- **fs-screen's stepping:**
  - `ctx.Now()` is the clock (frozen in its previews);
  - `ctx.Wake(view)` is called whenever a motion starts, instead of the row's own Heartbeat;
  - `Step(now)` returns true while moving, false when done;
  - with no `ctx.Wake`, a row still steps itself.
- **Layouts:** `ctx.Width` / `ctx.RowHeight` / `ctx.Layout` (`"Board" | "Phone" | "Tablet"`) re-place the row's parts with the preview's touchGeom numbers (FinalRows.Layouts):
  - titles at tx / ty / ts and dx / dy / ds;
  - controls right-anchored 18 px from the edge, scaled by K (0.82 phone / 0.86 tablet);
  - slider tracks 190 long;
  - headers 40 tall, the preview 120.
  - `RowHeight` may be the standard row's or the row's own: headers take < 60, the preview > 100, otherwise the layout's.
- **FinalLayout's item fields:**
  - `Display = "Decimal2"` (2 dp in 0.05 steps) and `"Opacity"` (Percent run backwards; the same as `Invert = true`);
  - `DeviceDesc` (per-device description, updated on Refresh);
  - `PadGlyph` (fixed pad text: A / B / X / Y round in their colours, others dark, "—" bare; else Shared.Input.Glyphs);
  - `DeviceKeys` / `DeviceDesc` keyed by the screen's `"Mouse"` as well as `"KeyboardMouse"`.
- **SettingsInk (fs-ink's final API):** the hover flick uses SettingsInk's own count and colour (`Flick(target)`); a press that changes nothing throws 7 (`Press(g, Green, 7)`). The other calls were already 1:1.
- **The final template (fs-import):** the OFF label now sits in its row (still hidden), so the −44.8 re-seat is gone; FinalRows only makes it visible.

The temporary `StarterGui.FinalRowsPreview` folder is deleted.

## The View API (for SettingsFinal)

```
local view = FinalRows.build(kind, prototype, item, binding, ctx)
```

**Arguments:**
- **kind:** `"Slider" | "Toggle" | "Picker" | "Stepper" | "Key" | "Header" | "Preview"`. `FinalRows.kindOf(item, device)` picks it; a picker becomes a stepper on Touch.
- **prototype:** `List.Prototypes[FinalRows.PrototypeName[kind]]`. A Stepper is built from the PickerRow. It is cloned, never changed. Passing nil uses `FinalRows.prototype(kind)`, a code-built stand-in with the §3 names.
- **item:** a FinalLayout item. It uses:
  - `Kind`, `Key`, `DeviceKeys`, `Label`, `Desc`, `Display`, `OnValue`, `OffValue`, `OptionLabels`, `Action`;
  - `Hint` / `PadHint` / `TouchHint` for headers;
  - `Tint` (Color3 or hex) for the R / G / B rows;
  - optional extras:
    - `Invert = true` (Outline Opacity shows `Min + Max − value`, so CrosshairOutlineT 0.2 reads 80);
    - `Values` (explicit option values);
    - `RowKind` (forces a kind).
- **binding:** `app.Settings` (SettingsBinding).
- **ctx:**
  - **Contract fields:**
    - `Ink`: SettingsInk or nil; nil works.
    - `Motion`: defaults to `Menus.Model.SettingsMotion`.
    - `Device`: `"Mouse" | "KeyboardMouse" | "Gamepad" | "Touch"`.
    - `Scale`: optional. Only a fallback for stroke widths; they are measured from the row once it is on screen.
    - `OnFocus(view)`: called when the row is clicked, dragged or starts listening.
    - `Sounds`: a function(cue), an object with `:Play(cue)`, or the app with `.Cue(cue)`.
  - **The screen's fields (SettingsFinal):**
    - `Now()`: the clock every motion is timed on (else `Clock`, else `os.clock`);
    - `Wake(view)`: called when a motion starts; the screen then calls `Step(now)` every frame until it returns false;
    - `Width`, `RowHeight`, `Layout` (`"Board" | "Phone" | "Tablet"`): the row's size and interior (see the second pass above).
  - **Optional fields:**
    - `PadStyle` (`"Xbox"` default);
    - `Clock` (default `os.clock`);
    - `Manual = true` (rows never self-step: for specs and previews);
    - `KeyBinds`, `KeyBindsController`, `Audio`, `CrosshairPreview` (override the modules; `false` = none);
    - `IsHeld(dir)` for the slider repeat.
  - Mutate `ctx.Device` and call `view:Refresh()` when the device changes. DeviceKeys, DeviceDesc and the key-cap look (pad glyphs) follow it.

**View fields:**
- `Gui`: the row Frame. **Parent and size it yourself.** It is named `<Kind>_<Key or Action>`, with the attributes `FinalRowKind` and `FinalRowKey`.
- `Height`: design px of the row as built (76.8 / 44 / 150 on the board; the layout's or `ctx.RowHeight` on phone and tablet).
- `Kind`, `Item`.
- `Hit`: an invisible full-row TextButton, ZIndex 0, Selectable, blank SelectionImageObject.
- `Focusables`: `{ Hit }`, or `{}` for Header and Preview.

**View methods:**
- `:Step(now) -> boolean`: true while something still moves, false when done. With `ctx.Wake` the screen steps the row; without it, a view steps itself with one Heartbeat that exists only while it moves. Nothing runs while idle, except E4's pulse while a key listens.
- `:Refresh()`: re-reads the binding, the device and the keys, and snaps with no motion. Call it on Show and on a device change. Live changes animate by themselves, because each row follows `binding.RowChanged` and `KeyBindsController.Changed`.
- `:Activate(object?) -> boolean`: click / tap / A / Enter.
  - Toggle flips.
  - Picker: the option holder that was clicked, or the next one for nil.
  - Stepper: `◀` / `▶` clamp; nil goes to the next and wraps.
  - Key: starts listening. On a pad it is read-only and shakes.
  - Slider: false.
  - Enter (Kit.activate) on `Hit` is already bound. One press arriving twice within 0.08 s counts once.
- `:Adjust(dir) -> boolean`:
  - Slider: ±5 shown units on 0–100 rows and RGB, 1 step otherwise. Holding ← / → or the D-pad repeats after 0.4 s, every 0.08 s.
  - Toggle: dir > 0 is ON.
  - Picker: wraps.
  - Stepper: clamps.
  - Key: false.
- `:Hover(on)`: idempotent. It is also wired from `Hit.MouseEnter` / `MouseLeave`; call it for pad focus too (I4 flick, 0.35 s cooldown).
- `:ResetToDefault(delay)`: M12. Sliders glide 0.38 s; toggles and pickers play M6 / M7; keys call `KeyBindsController:Reset(action)`.
- `:Inspect()`: Kind, Key, Value, Fraction / Shown / On / Index / Listening / Label… for bridges and specs.
- `:IsBusy()`.
- `:Destroy()`: also destroys `Gui`.

**Helpers:** `FinalRows.kindOf`, `.format(item, row, value)` (D3 units), `.keyText(name)` (LSHIFT / LALT / LMB…), `.padGlyph(action, style)`, `.prototype(kind)`, `.prototypes()`, `.PrototypeName`, `.Heights`, `.RowWidth`, `.Kinds`, `.SampleCue`.

## How it is built

- **Clock-driven motion.** Every moment is an eased value read from SettingsMotion (`T.Hover`, `T.Press`, `T.Slider`, `T.Toggle`, `T.Picker`, `T.Stepper`, `T.Rebind`, `T.Reset`). Step paints it, so specs drive it with a fixed clock.
- **Transparency.** After build, rows never write Background / Image / Text / UIStroke transparency (a spec checks this). State alpha goes through a UIGradient on the part (`RowAlpha`, or the part's own gradient, re-mapped); neither UiScreens.Transitions nor Fade touch gradients:
  - the ON / OFF labels;
  - glows;
  - option art;
  - PRESS A KEY;
  - the outline opacity.
- **Glows (E2).**
  - The template's `Glow` pictures (toggle ImageTransparency 0.45, option 0.61) are the rest look.
  - A `GlowHover` copy (made at build, transparency 0.1) fades in for hover and the ON flash (×1.4).
  - The slider knob and the key cap get a green / red UIStroke ring instead, because the template has no glow there.
- **Ink, through `ctx.Ink`.** Nothing is drawn when Ink is nil or the row isn't on screen. The ink moments follow the preview:

  | Kind | Ink | Call |
  |---|---|---|
  | Hover (any) | I4 | `Flick(control)` (SettingsInk's own count and colour) |
  | Toggle turning ON | I5 | `Press(knob, green, 6, 2.0)` at +0.13 s |
  | Picker pick | I6 | `Land(option, green, { Size = 1.45, Hold = 0.12, Fade = 0.3, Drops = 6 })` at +0.06 s |
  | Stepper step | I6 | `Flick(box, green, 3)` |
  | Slider release | I7 | `Dot(knob, green, 3)` |
  | Key bound | I8 | `Land(cap, green, { Size = 1.5, Hold = 0.12, Fade = 0.3, Drops = 6 })` |
  | Key taken or reserved | I8 | `Press(cap, red, 5, 1.3)` |

  The brief said "press M4 + burst I3 on every kind". Here I followed the plan's I-table and the preview instead:
  - I3 is the burst for *buttons* (SAVE / RESET / BACK, the screen's job);
  - each row kind has its own press ink (I5–I8);
  - a plain I3 `Press(g, Green, 7)` fires only when a press changes nothing (re-picking the picked option).
  - Every kind still gets the M4 press motion: the toggle squash, the option squash, the stepper nudge, the key sink.
- **Sounds (E11).** `Hover`; `Select` (picks, steps, listen); `Toggle` (flip, key bound); `Tick` (each 5 shown units while a slider moves); `Error` (deny). Volume rows also play SettingsInkShot's sample cues on release / nudge (AudioController, throttled 0.25 s).
- **Keys.**
  - They use KeyBinds + KeyBindsController, as SettingsInkShot does.
  - Only one cap listens at a time.
  - Capture answers nil (Escape, the Roblox menu, the 5 s timeout): listening stops.
  - A reserved key (or a Set error) shakes red (±7 px × 3 swings, 0.3 s, a red ring for 0.6 s, the description red) and starts a fresh capture.
  - `Result.Moved`: that action's cap (found among live views, same ctx first) shakes red still showing the key it lost, then pops to its new key / spare after 0.45 s with a green land (the preview's 4.05 → 4.5 s).
  - Pads: the fixed glyph from `Shared.Input.Glyphs`:
    - A / B / X / Y are round coloured caps (the preview's colours);
    - the D-pad shows ▲ ▼ ◀ ▶;
    - stick presses show L3 / R3;
    - actions without a pad button show a grey "—" with no cap.
- **The template's quirks, handled:**
  - Option, OptionSelected and Keycap are ImageButtons. Every button already in a row is made non-Selectable and presses the row; options are rebuilt from their `Art`, `Glow` and `Label` children, so no nested button can take the click.
  - The ToggleRow's `OffLabel` ships hidden: it is shown (the state picks it through its gradient). The glow is moved behind the pill. (The −44.8 re-seat of the first import is gone: the final template places it in the row.)
  - The PickerRow's two sample options sit around x 875–1067: options are laid out from the controls' edge (1311.2), right to left.
  - PreviewBox ships a static Figma crosshair: the drawn fallback re-uses its lines and outlines; when MatchHud's real CrosshairPreview is found, the static one is hidden.
  - Text boxes are sized at FredokaOne's ×1.155 (the importer's rule).
- **Settings outside SettingsLayout.** A field that is in SettingsConfig but not in SettingsLayout still builds (Min / Max / Values / Default come from SettingsConfig). **But SettingsBinding only writes keys SettingsLayout lists.** (Closed 2 Nov: fs-systems added the SettingsLayout rows for HitSounds / MuteInBackground / Shadows / Particles / UiScale, and the spec shows they stick.)

## Owed / for others

- **fs-screen** (its calling convention, 2 Nov, is supported as sent):
  - parent, size and position each `view.Gui`;
  - pass `Now` / `Wake` / `Width` / `RowHeight` / `Layout` in ctx, and step a woken row until `Step` returns false;
  - chain `view.Focusables`;
  - route `HandleAdjust(object)` → `view:Adjust(dir)` and the screen's Activate → `view:Activate(object)`;
  - call `view:Hover` for pointer and pad focus, `view:Refresh()` on Show and on a device change, and `view:ResetToDefault(0.04 * i)` for M12;
  - `view:Destroy()` on Destroy.
  - Row fades: its tracking fader on live transparencies works; the rows' state lives in gradients on top.
- **Lead / fs-systems:** nothing owed. The five fields' SettingsLayout rows exist and stick (checked 2 Nov). The I3 call stands, per the lead: rows keep I5–I8, and I3 is the screen's button burst.
- Not verified here (lead's playtests): real mouse drag and hover in a running client; KeyBindsController's real capture; MatchHud's real CrosshairPreview inside the row (only the drawn fallback ran in Edit mode); pad glyph fonts for ▲ ▼ ◀ ▶ on console.
