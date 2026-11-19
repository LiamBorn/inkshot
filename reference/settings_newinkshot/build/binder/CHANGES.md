# Binder helper records (NewInkShot Settings build, 2026-11-18 → 19)

Scope: CONTRACT §2 "binder" / §4 — `Menus.Model.TabsLayout`, `Menus.Screens.SettingsTabs` (+ child modules) and the specs
`Tests.Menus.TabsLayout.spec`, `Tests.Menus.SettingsTabs.spec`. Nothing else in the place is edited (SettingsFinal, FinalRows,
FinalLayout, the facade and every template untouched). Local sources: `build/binder/src/` (= the "after" copies).

## Modules (all new)

| Studio path | Local file | Role |
|---|---|---|
| `Menus.Model.TabsLayout` | `src/TabsLayout.lua` | the five tabs, rows in the plan's order, device filters, hide-until-available, value maths in game units |
| `Menus.Screens.SettingsTabs` | `src/SettingsTabs.lua` | the MenuTypes.Screen: bind, Show / Hide (UiScreens + OpenWipe reveal), pad binds 3101 (X RESET TAB, Y LOBBY), blur, status line, Destroy |
| `…SettingsTabs.Util` | `src/SettingsTabs.Util.lua` | motion adapter (SettingsTabsMotion, else the plan's numbers), clock anims, tracking transparency fader, text / box helpers |
| `…SettingsTabs.Rows` | `src/SettingsTabs.Rows.lua` | one row per kind: Slider (− / + hold-repeat, drag), Toggle, Drop, Key (capture, D8 clash, trash), Swatch |
| `…SettingsTabs.Popup` | `src/SettingsTabs.Popup.lua` | the dropdown list (opens upward near the bottom) and the COLOR palette |
| `…SettingsTabs.Layout` | `src/SettingsTabs.Layout.lua` | devices (PC / TV / tablet / phone), pages, tabs (M2), info swap, focus, scroll, pop-outs, RESET TAB, LOBBY |
| `…SettingsTabs.Paint` | `src/SettingsTabs.Paint.lua` | the frame: every motion from the screen's clock (M1, M2, M3–M5, M11, M12, M15) |
| `…SettingsTabs.Input` | `src/SettingsTabs.Input.lua` | input wiring, hover, wheel, touch drag, the pad hint line + LB / RB glyphs |
| `…SettingsTabs.Bridge` | `src/SettingsTabs.Bridge.lua` | DevBridge "TabsBridge" (Studio only) |
| `…SettingsTabs.StandIn` | `src/SettingsTabs.StandIn.lua` | a code-built stand-in template (specs without the import) |

Pushed sizes / checksums: see "Pushes" below.

## Pushes

Every source below was sent to Studio, compile-checked with `loadstring` and its length + checksum matched the local
file before anything was written (staged in `_G.SettingsTabsPush` while the place-wide lock and the build's `.studio_lock`
were held by others, 2026-11-18 23:50 → 00:02 EST).

| Studio path | Local file | Bytes | Checksum |
|---|---|---|---|
| `Menus.Model.TabsLayout` | `src/TabsLayout.lua` | 25311 | 1100971213 |
| `Menus.Screens.SettingsTabs` | `src/SettingsTabs.lua` | 31780 | 3747607595 |
| `…SettingsTabs.Util` | `src/SettingsTabs.Util.lua` | 18612 | 1403294187 |
| `…SettingsTabs.Rows` | `src/SettingsTabs.Rows.lua` | 37762 | 3851960403 |
| `…SettingsTabs.Popup` | `src/SettingsTabs.Popup.lua` | 10017 | 2596807509 |
| `…SettingsTabs.Layout` | `src/SettingsTabs.Layout.lua` | 25685 | 2025011891 |
| `…SettingsTabs.Paint` | `src/SettingsTabs.Paint.lua` | 10807 | 2595320861 |
| `…SettingsTabs.Input` | `src/SettingsTabs.Input.lua` | 9760 | 1668585604 |
| `…SettingsTabs.Bridge` | `src/SettingsTabs.Bridge.lua` | 7915 | 1862905207 |
| `…SettingsTabs.StandIn` | `src/SettingsTabs.StandIn.lua` | 10364 | 1192390890 |
| `ServerStorage.Tests.Menus.TabsLayout.spec` | `src/TabsLayout.spec.lua` | 8456 | 3872692687 |
| `ServerStorage.Tests.Menus.SettingsTabs.spec` | `src/SettingsTabs.spec.lua` | 14138 | 1887831917 |

Written into the place 2026-11-19 00:23 EST (12 new ModuleScripts, nothing existing touched; every Source read back with the
same length + checksum as the table).

Later lead rounds changed some of these (the table above is the binder's own push): `SettingsTabs` and `SettingsTabs.Bridge` in rounds
2–3, and `SettingsTabs` + `SettingsTabs.spec` in round 4 (2026-11-19, the crosshair preview fits its box): now 35004 / 3336825781 and
16072 / 1253206516. `src/` holds the current copies; the record is `../lead/CHANGES.md`.

## Spec results (Edit, filtered, 2026-11-19 00:23–00:26 EST)

- `Filter = "Menus/TabsLayout"`: **9 passed, 0 failed** (3.9 s).
- `Filter = "Menus/SettingsTabs"`: **12 passed, 0 failed** (4.3 s) — on the real `Drafts.SettingsScreen_Tabs` (not the stand-in).
- `Filter = "Menus"` (everything under Menus, SettingsFinal / FinalRows / SettingsBinding … included): **328 passed, 0 failed,
  2 skipped** (60 s).
- Edit probe on the real template (fake app): `Motion = "SettingsTabsMotion"`, the 🆕 rows listed (the systems push is in),
  GENERAL 14 rows on mouse + keyboard, VISUALS 10, KEYBINDS 18, CROSSHAIR 7, AUDIO 8; scroll thumbs on every tab; Heartbeat
  fires in Edit (12 / 0.25 s), so the "no stepping while idle" spec really ran. Window-relative boxes match the GENERAL board:
  FIELD OF VIEW row 48, 145.5 (Figma 47.6, 145.4), its fill 184 px (Figma 183), CONTROLLER DEADZONE fill 83 (83), info
  title y 155.5 (155.8), TOGGLE MATCH INFO's knob 442.0 (442.8), SCROLL WHEEL EQUIP's knob 493 (493.7).
- `screen_capture` of an Edit preview timed out twice (Studio not drawing in the background): no picture taken; the preview
  copy was removed.

## Notes for the lead

- **The facade:** add the branch `if design == "Tabs" then return (require)(script.Parent.SettingsTabs).new(app, parent, gui, screens) end`
  in `Menus.Screens.Settings.tryDesigner` (and "Tabs" in `Settings.Kind`). Please also forward Back:
  `HandleBack = function(self) local h = self._inner.HandleBack; return h ~= nil and h(self._inner) end` — SettingsTabs
  closes an open dropdown / palette there first. (Without it B / Backspace still close the pop-out: SettingsTabs binds its own
  `SettingsTabsBack` action at 3101 while a pop-out is open.)
- **Template expectations** (checked against `Drafts.SettingsScreen_Tabs` at 00:05 EST): `Screen.Window` (Offset 1149 x 820 +
  UIScale "Fit"), `Window.Tabs.Tab1..Tab5` (Shadow, Plate, Label{Shadow, Text}), `Window.Close`, `Window.List.{Panel, Rows,
  Thumb}`, `Window.Divider`, `Window.Info.{Panel, Preview.Box, Title, Underline, Description, Foot.{Lobby, ResetTab}}`,
  `Screen.Prototypes.{SliderRow, ToggleRow, DropRow, KeyRow, SwatchRow, Outline73, Outline108}`; `Squares` / `ServerStatus`
  are found anywhere under Screen (they sit in Board).
- **Backdrop:** while Settings is up the menu facade still shows its "Pause" backdrop (PauseDim scrim 42 % + its own blur 6);
  the plan shows the world blurred with no scrim (D18). SettingsTabs adds `Lighting.SettingsTabsBlur` (the gui's Blur 12);
  removing the scrim is a Menus change (settingsOnlyPresentation Backdrop) — the lead's call.
- **Lobby HUD:** not hidden by the binder (LobbyController owns LobbyScreen); the plan's "the lobby HUD hides" needs a
  LobbyController hook if wanted.
- **Motion module:** `Menus.Model.SettingsTabsMotion` is used when it loads (`Inspect().Motion == "SettingsTabsMotion"`),
  else the plan's numbers built into `SettingsTabs.Util.Fallback`.
