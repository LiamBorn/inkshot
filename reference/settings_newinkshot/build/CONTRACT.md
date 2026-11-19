# NewInkShot Settings (5 tabs) build: shared contract

Written by the lead (session "Plan + videos for the new Settings (NewInkShot)") on 2026-11-18 23:30 EST, before the helpers
start. Code against the names here. If something here is wrong or missing, tell the lead in your report; don't invent another name.

## 0. What we're building

The user, 2026-11-18, after the plan's ★ picks were applied: **"Build it"**.
- The plan is `reference/settings_newinkshot/PLAN.md` (§3 look + screen tree, §4 rows → fields, §5 every tween M1–M15, §6 devices,
  §7 the build route, §8 D1–D26, **all ★ chosen**). Page: https://claude.ai/artifact/UpGYfBBzh71b9ue47wxrj6.
- The motion spec is the preview engine `reference/settings_newinkshot/preview/settingsnew.js` (SN.build, the M# calls, `SN.VAL`,
  `SN.DROPS`, `SN.TOG`, `SN.EXTRA`, `SN.DESC`, `SN.KEYS`, `SN.MORE_KEYS`, `SN.PAD`, `SN.SWATCHES`, `SN.HIDE`) + `preview/demos.js`.
  When PLAN.md and the preview disagree on a number, the preview wins.
- The row → code map is `reference/settings_newinkshot/source/code_map.md` (every live field, range, default, reader, the key-bind
  rules, the facade, SettingsFinal's plumbing E1–E12).
- It replaces the live FinalSettings (`Design = "Final"`, Menus.Screens.SettingsFinal), which stays in the place as the rollback.

**The user's standing rules (never break):**
- No ink splats on this screen (D4). The SPAWN wipe on open stays (UiScreens OpenWipe, Speed 3 / Hold 0.1); no wipe on close.
- Hover keeps the Figma colours: motion only (grow, outline), never a recolour. A calm screen at rest: nothing loops while idle
  (the key capture's "PRESS A KEY" pulse is the only exception, and only while capturing).
- Unusable buttons are HIDDEN, not greyed: LOBBY only in a leavable match, RESET TAB only when the tab differs from its defaults,
  the four 🔧 rows (AUTO FIRE, SAFE AREA, SHOW VERIFIED BADGE, VISUALIZE SOUND EFFECTS) not listed at all (D14).
- Reduce Motion is ignored game-wide (`HonorReducedMotion = false`): every motion plays for everyone.
- Luckiest Guy draws lowercase as small capitals: keep each text's own case (the frames use capitals).
- Values print in game units (82 · 1.00 · 0.11 · 80 %), never the frame's "85.0".
- Never publish the game. Nothing in Figma changes except TEMP pages under `reference/admin_dashboard/build/.figma_lock`.

## 1. Studio and the sharing rules (every helper)

- WIP place: `list_roblox_studios` → the one named "WIP (placeId: 116196356143708)". Today's id `48705b83-f369-4827-b93d-5955055fe814`;
  **it changes when Studio restarts** (the lead asked the user to restart Studio: it held 15 GB). After any "Target is not reachable"
  / "Place is not open", re-list, re-check `game.PlaceId == 116196356143708` and re-verify your pushes by checksum.
- Load tools: ToolSearch `select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__search_game_tree,mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__list_roblox_studios`.
- Read the memory note `~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/wip-place-codebase.md` first (sandbox limits,
  FreshRequire, the test runner, the push recipes). **Studio's HTTP to this Mac is BLOCKED** (Assistant allowlist): no GetAsync pushes.
  - New scripts: `multi_edit` with `className` + an empty `old_string` (whole content), or `execute_luau` setting `.Source` from an
    inline long string (`[==[ ... ]==]`; a newline right after `[==[` is dropped). Keep every script ≤ ~35 KB so one call carries it
    (split big modules into child ModuleScripts). After every push, compare `#Source` and the checksum `h = (h*31 + byte) % 2^32`
    with your local file.
  - Existing scripts: `multi_edit` exact strings only, after checking the live checksum against your local "before" copy.
  - `execute_luau` can create a spec under ServerStorage.Tests: create `XSpec` then rename it `X.spec`; dotted names can't be
    addressed by multi_edit / script_read, so edit specs from execute_luau (`string.find(src, old, 1, true)` single-match replace).
- Specs: `local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)(); F.new():Require(game.ServerStorage.DevTools.TestRunner).RunDetailed({ Filter = "X" })`.
  Run them inside `task.spawn`, write `result.Report`'s first line + `result.Failures` to an attribute on ServerStorage.DevTools, and
  read it in a later call. Filtered specs only, never the full suite (the lead runs that).
- **The build's Studio lock** `reference/settings_newinkshot/build/.studio_lock` (mkdir = take it; write `owner` = who / what / until;
  `rm -r` = release): take it around every spec run and every push > 10 KB; wait while someone else holds it. Never start or stop a
  playtest (the lead runs them; while `reference/admin_dashboard/build/.playtest_lock` exists, read-only work only).
- Records: keep `reference/settings_newinkshot/build/<your folder>/CHANGES.md` with before / after copies (`before/`, `after/`) and
  checksums of every script you touch or create. Don't write memory files. Don't touch another helper's files; ask the lead.
- Hot files only the lead edits: `Menus.Screens.Settings` (the facade), `StarterGui.UI.SettingsScreen` and any template in
  `StarterGui.UI.Drafts`, `UiScreens`, `ScreenPolicy`, `Menus` (the menu facade).

`Menus` = `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus`. Specs live in `ServerStorage.Tests.Menus`
(screen) and next to the system they test (systems).

## 2. Who owns what

| Who | Folder | Owns (Studio) |
|---|---|---|
| **lead** | `build/lead/` + `reference/settings_tabs_figma_export/` | the Figma import and the runtime template `StarterGui.UI.Drafts.SettingsScreen_Tabs` (§3), `Menus.Model.SettingsTabsMotion` (§5, pushed first), the facade branch `Design == "Tabs"`, swap / rollback, the full suite, every playtest, the final records |
| **binder** | `build/binder/` | `Menus.Screens.SettingsTabs` (new, may have child modules), `Menus.Model.TabsLayout` (new), specs `Tests.Menus.SettingsTabs.spec`, `Tests.Menus.TabsLayout.spec` (new) |
| **systems** | `build/systems/` | the 8 🆕 `SettingsConfig` fields and their readers (§6), the trash rule `KeyBinds.Clear(id, 1)` (D24), their specs |

## 3. The runtime template (the lead builds it; the binder codes against it)

`StarterGui.UI.Drafts.SettingsScreen_Tabs` until the swap, then `StarterGui.UI.SettingsScreen` (the live FinalSettings template is
parked as `Drafts.SettingsScreen_Final`). Until the lead says "template ready", build against these names with a code-built stand-in.

```
SettingsScreen (ScreenGui) IgnoreGuiInset true · ScreenInsets DeviceSafeInsets · ZIndexBehavior Sibling · ResetOnSpawn false
  attributes: Design = "Tabs", DesignWidth 1920, DesignHeight 1080, Figma, Note, Blur = 12, LobbyButton = true, LobbyConfirm = true
  Screen (Frame, full screen, transparent)
    Squares (Frame, full screen)      E1: tiled ImageLabel "SquareTile" + UIGradient (SELECT A MODE / Party Invite's art)
    ServerStatus (Frame, top right)   D9: Region, Pin, Ping, FPS, Version (as PartyScreen's; GameplayHUDNew's ServerStatus module fills it)
    Window (Frame) Offset 1148.83 x 819.84, AnchorPoint 0.5 0.5, Position {0.5,0},{0.5,0}; UIScale "Fit" (the binder sets it)
      Tabs (Frame)  > Tab1 .. Tab5 (ImageButton, transparent) > Shadow (ImageLabel; drawn only under the selected tab),
                                                              Plate (ImageLabel, white art: ImageColor3 / ImageTransparency = state),
                                                              Label (TextLabel, Luckiest Guy; see "texts" below)
      Close (ImageButton) > Rim, Face (ImageLabel), X (text)
      List (Frame)  > Panel (Frame), Rows (ScrollingFrame: transparent, ClipsDescendants, ScrollBarThickness 0, CanvasSize 0),
                      Thumb (Frame, #ADACB3)
      Divider (Frame)
      Info (Frame)  > Panel (Frame), Preview (Frame > Box; the binder parents the live crosshair preview into Box),
                      Title (text), Underline (Frame), Description (TextLabel, wraps),
                      Foot (Frame) > Lobby, ResetTab (ImageButton > Face, Rim, Label (text))
    Prototypes (Folder, never drawn) > SliderRow, ToggleRow, DropRow, KeyRow, SwatchRow, Outline108, Outline73
```

**Geometry:** every GuiObject under Window is in **Offset design px** (the board's 1920 × 1080 px, unscaled), AnchorPoint
(0.5, 0.5), `Position` = the box centre relative to the parent's top-left, `Size` = the box size. The Window's UIScale "Fit" maps
design px to the screen (`min(W/1920, H/1080)`, × 0.92 on a TV, × 0.95 on a phone: PLAN §6). No `Base*` / `FitLine` attributes
under the Window (UiScale.Attach must not resize anything there). Texts have a fixed `TextSize` (TextScaled off).

Window-relative boxes (x, y = top-left in the 1148.83 × 819.84 window; from the GENERAL board, D1 / D2 applied):

| Part | x | y | w | h |
|---|---|---|---|---|
| Tabs.Tab1..Tab5 | 0 / 206.4 / 412.8 / 619.2 / 819.6 (approx.) | 61.1 | 203.5 (Tab5 209.0) | 48.3 |
| Close | 1067.8 | 0 | 81.0 | 73.8 |
| List | 36.4 | 127.7 | 536 | 692.2 |
| List.Rows (viewport) | 36.4 | 127.7 | 528 | 692.2 |
| List.Thumb | 564.8 | 127.7 | 7.7 | (content-sized) |
| Divider | 581.4 | 127.7 | 7.7 | 692.2 |
| Info | 589.1 | 127.7 | 403.2 | 692.2 |
| Info.Foot (Lobby, ResetTab) | 607.1 / 796.7 | 745.8 | 177.6 each | 50.0 |

The lead's import README (`reference/settings_tabs_figma_export/README.md`) will list the exact boxes; trust it over this table.

**Row prototypes** (Frames sized to the row, 514 wide; children in row-relative design px, AnchorPoint 0.5):
- `SliderRow` (514 × 108.5): `Face` (ImageLabel, white art tinted #353545), `Rim` (ImageLabel, #4A495E), `Title`, `Caption`,
  `Minus` (ImageButton > `Shape`, `Glyph`), `Track` (ImageLabel #22202C), `Fill` (Frame, ClipsDescendants; its width = the value
  share of the track) > `Art` (ImageLabel, the full-length blue gradient, anchored to the track's left), `Plus` (ImageButton >
  `Shape`, `Glyph`), `ValueBox` (Frame > `Shadow`, `Box`, `Value` (TextLabel, Montserrat ExtraBold, centred)).
- `ToggleRow` (514 × 73): `Face`, `Rim`, `Title`, `Caption`, `Toggle` (ImageButton > `Pill`, `KnobOff` (pink #F5017C, left),
  `KnobOn` (green gradient, right)).
- `DropRow` (514 × 73): `Face`, `Rim`, `Title`, `Caption`, `Dropdown` (ImageButton > `Shadow`, `Box`, `Value`, `Arrow`).
- `KeyRow` (514 × 72): `Face`, `Rim`, `Title`, `Key1`, `Key2` (TextButtons, Luckiest Guy, white), `Trash` (ImageButton > art).
- `SwatchRow` (514 × 72): `Face`, `Rim`, `Title`, `Swatch` (ImageButton > `Shadow`, `Box` (white; ImageColor3 = the colour)).
- `Outline108` / `Outline73` (ImageLabel, white 3 px slanted outline, 521 wide; the M3 hover / M14 pad-focus outline): the binder
  clones the one for the row's height and lays it 4.6 px around the row (x −4.6, y −4.3).
- Rows with no caption (KEYBINDS, COLOR) centre the title; the planner may emit a missing `Caption` as nothing: check `FindFirstChild`.

**Texts:** a text with a Figma drop shadow is a Frame named as the text holding two TextLabels, `Shadow` (below) and `Text`; a
plain text is one TextLabel. Set words through one helper that handles both (`setText(part, s)` sets `.Text` on the part or on its
`Shadow` + `Text` children). Fonts: Luckiest Guy (titles, tabs, values in dropdowns, keys, the X, foot labels, info title),
BuilderSans Bold (captions; Figma Inter Bold, D5), Montserrat ExtraBold (slider values), Montserrat SemiBold (descriptions).

## 4. Module APIs

### 4.1 `Menus.Model.TabsLayout` (binder)

Five tabs `{ Id, Label, Rows }` with Ids `General`, `Visuals`, `Keybinds`, `Crosshair`, `Audio` and labels GENERAL, VISUALS,
KEYBINDS, CROSSHAIR, AUDIO. Rows in the plan's order: the frame's rows (PLAN §4a, the ★ copy fixes applied, the 🔧 rows left out),
then the kept live rows (§4c, `SN.EXTRA` order and device filters), KEYBINDS = the 8 frame rows then the 10 live binds (§4b).
Each row: `{ Kind = "Slider" | "Toggle" | "Drop" | "Key" | "Swatch", Title, Caption?, Field? (SettingsConfig field), Info = { Title, Text },
Devices? = { "Mouse" | "Gamepad" | "Touch" }, Options? (Drop: { {Label, Value} }), Format? (Slider), Action? (Key: KeyBinds action id) }`.
Ranges, steps and defaults come from SettingsConfig / SettingsLayout at runtime (never copied numbers). Descriptions: FinalLayout's
`Desc` / KeyBinds' Hint wording; the frame's own words where it has them (`SN.DESC`).

### 4.2 `Menus.Screens.SettingsTabs` (binder)

A `MenuTypes.Screen` built by the facade like SettingsFinal: `SettingsTabs.new(app, parent, gui, screens)`, with
`Show / Hide / Layout(size, compact) / Step(dt, now) / DefaultFocus / HandleAdjust(object, dir) / HandleTab(dir) / Destroy`.
It owns the whole screen: tabs, rows (every control: − / + with hold-repeat, track drag, toggle, dropdown, key capture with two
slots + trash + the D8 clash rule, swatch + palette), the info panel (hover / focus / tap → title + description; the CROSSHAIR
preview), scrolling (wheel 90 px eased 0.42 s, drag, pad keeps focus in view, the thumb only when it scrolls), the foot (LOBBY D11,
RESET TAB D12, SURE? / LEAVE? first, 3 s disarm), the X, the blur (E2: Lighting BlurEffect Size from the gui attribute `Blur`) and
hiding the lobby HUD while open, the flush on close (D26), every motion M1–M15 from `SettingsTabsMotion`, the devices (PLAN §6:
PC, console ×0.92 + hint line + focus outline + LB / RB, tablet, phone: no KEYBINDS tab on touch, captions hidden on a phone, the X
beside the tabs), and a DevBridge BindableFunction `TabsBridge` in the screen clone (Inspect / Press / Tab / Device / Freeze) for
specs, previews and the lead's playtest. Reuse SettingsFinal's plumbing (its transparency fader against UiScreens' Transitions,
OnReveal, the pad binds at 3101 (X = RESET TAB, Y = LOBBY), App.CanQuitMatch / App.QuitMatch, the key capture through
KeyBindsController, the crosshair preview) by copying what you need: never edit SettingsFinal.

## 5. `Menus.Model.SettingsTabsMotion` (lead; pushed before the binder needs it)

PLAN §5 as data, the live SettingsMotion vocabulary: `T.<Moment>.<Part> = { Time, Style, Dir, Delay?, Stagger?, From?, Peak?, ... }`
plus `C` (colours), read through `SettingsTabsMotion.info(entry) -> TweenInfo`. The lead posts its exact shape in
`build/lead/CHANGES.md` when pushed; until then use PLAN §5's numbers.

## 6. The 🆕 fields (systems)

| Field | Type · range · default | Reader |
|---|---|---|
| `ControllerDeadzone` | number 0–0.50, step 0.01, **0.11** | InputProcessor (replaces InputConfig `LookDeadZone` for the look stick) |
| `ScrollWheelEquip` | boolean, **true** | the wheel slot cycle (`HandleWheel` / `WheelCyclesSlots`) |
| `ToggleMatchInfo` | boolean, **false** | MatchHud `boardHeld`: a press toggles the board instead of hold-to-show |
| `ReducedVignettes` | boolean, **false** | InspectVignette, the low-health edge, the enemy-ink border, ScreenFx vignettes |
| `ShowDeathEffects` | boolean, **true** | FXController.playDeathBurst (the goo burst) |
| `ShowNametags` | boolean, **true** | EnemyBars name, TitleController overhead titles, lobby name tags |
| `DamageMarkerType` | string "Stacked" / "Static" / "Off", **"Stacked"** | CombatTextScreen (Stacked = today; Static = one running total; Off = none) |
| `OverrideSpecial` | boolean, **false** | CrosshairRig.styleFor → the default crosshair class while a special is out |

Each goes in `SettingsConfig.Fields` + `Types.Player` + every schema that validates saved settings (client and server), the way
HitSounds / MuteInBackground / Shadows / Particles / UiScale / MatchView were added (`reference/final_settings/build/systems/`,
`reference/camera_view_setting/build/CHANGES.md`). D24: the trash clears both keys of an action (`KeyBinds.Clear(id, 1)` must be
allowed; the action then has no keyboard key and shows "—"; RESET TAB restores the defaults).
