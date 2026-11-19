# FinalSettings build: shared contract

Written by the lead session (SettingsPlan) on 2026-11-02, before any session starts.
Every session codes against the names here. If something here is wrong or missing, message the lead. Don't invent a different name.

## 0. What we're building

The user's request, 2026-11-02: "Now implement the SettingsPlan into Studio under the WIP place", in three parts:
- **Import:** bring every frame in from Figma, scaled for Mobile, Console and PC.
- **Motion:** use the plan's animations, tweens and effects.
- **Account:** remove the Account page from the plan, and don't build it in Studio.

The plan:
- `reference/final_settings/PLAN.md` holds every number. Read §3–§6 and §8.
- The page is https://claude.ai/artifact/5p73XSRkXePNxJmkFkVMdV.
- The preview engine is `reference/final_settings/preview/settings.js` + `demos.js`. It is the motion spec: when PLAN.md and the preview disagree, the preview's numbers win.

**Four pages only:** GENERAL, AUDIO, GRAPHICS, CONTROLS.
- The **ACCOUNT page is out.** No Profile / COPY ID, no Streamer Mode, no Redeem Code, no Credits row, so no M16–M18 and no Redeem part of I10.
- In Figma the Account tab is hidden (`visible = false`) on the four pages, and the Account page frame is left alone.
- The rail has 4 tabs, from the same top and with the same spacing. It simply ends after CONTROLS.

**Every ★ pick in PLAN §8 applies** (D1–D28 except D11 / D12's Account parts), plus the user's later asks of 2 Nov:
- Ink splats I1–I10 (PLAN §5a): the game's `Client.UI.InkSplat` kit, ink `TimeScale` 4 (the kit's own setting), splat size knob 0.6.
- Textures, halftone only (PLAN §5c): fine halftone in the panel's top-right corner and bold halftone at the open tab's right end. They are baked into the panel / tab pictures by the import.
  - The stripes and the grunge were removed at the user's request. **Never add them back.**
- Corner splats (PLAN §5d): the Map Voting voter splat (white, tinted `#49F365`):
  - three behind the panel (top-left, top-right, bottom-right);
  - one on the border (bottom-left).
  - They are static and come with the panel.
- **New, 2 Nov: the selected-tab splat.** The same splat sits on the left side of the selected tab: 147 px, Figma rotation 9° (Roblox `Rotation = -9`), centre 8 px in from the tab's left edge and 66 px down from its top.
  - It moves with the selection. On a tab switch it jumps to the new tab and **lands there** with `InkSplat.land(t, InkSplat.Presets.Stamp, sign)`, throwing 6 droplets.
  - It *is* the plan's I2 tab splat now: I2 no longer lays a second, transient splat. The same goes for I1's "small splat under the active tab" on open: the selected-tab splat lands there and stays.
- **No gooey border, ever** (tried and undone 2 Nov).
- Nothing loops while the screen is idle, except E4's listening pulse while a key is being captured.

## 1. Studio and the sharing rules (every session)

Studio:
- `studio_id = be834789-2c32-4110-8381-143fd213f677`. It can change on a reconnect: call `list_roblox_studios`; the place name is "WIP (placeId: 116196356143708)".
- Load the tools with ToolSearch `select:mcp__Roblox_Studio__execute_luau,mcp__Roblox_Studio__script_read,mcp__Roblox_Studio__script_grep,mcp__Roblox_Studio__multi_edit,mcp__Roblox_Studio__inspect_instance,mcp__Roblox_Studio__search_game_tree,mcp__Roblox_Studio__get_studio_state,mcp__Roblox_Studio__screen_capture,mcp__Roblox_Studio__list_roblox_studios`.
- Read the project memory note `wip-place-codebase.md` first. It is in `~/.claude/projects/-Users-liamsantos-Roblox-Splatoon/memory/`, and it holds the sandbox limits, FreshRequire, the test runner and the push recipe.

Editing rules:
- **Existing scripts:** edit only with `multi_edit` exact strings, after checking the old source's checksum `(h*31+byte) mod 2^32`.
- **Whole-file pushes:** only for scripts you created, through the push recipe (local file → `python3 -m http.server <your port>` → GetAsync → checksum → `ScriptEditorService:UpdateSourceAsync`).
- **Ports:**

  | Session | Port |
  |---|---|
  | import | 8951 |
  | screen | 8952 |
  | rows | 8953 |
  | ink | 8954 |
  | systems | 8955 |
  | lead | 8950 |
- **Playtests:** never start or stop one. The lead runs every playtest.
- **The lock:** `reference/admin_dashboard/build/.playtest_lock` (mkdir = take it; an `owner` file says who / what / until when; `rm -r` = release). While it is taken by anyone, do read-only work only.
- **Specs:** run filtered specs only (`RunDetailed({ Filter = "..." })` through FreshRequire), never the full suite; the lead runs that. Keep each `execute_luau` under ~25 s; put long runs in `task.spawn` and write the result to an attribute.

Records and reporting:
- Keep `reference/final_settings/build/<your folder>/CHANGES.md` with before / after copies and checksums of every script you touch.
- Don't write memory files.
- When you finish, or when you're blocked, message the lead with SendMessage `to` = the lead's session id: what is pushed (path + checksum), what is still owed, and what you need.
- Hot shared files nobody but the lead edits:
  - `Menus.Screens.Settings` (the facade);
  - `StarterGui.UI.SettingsScreen` (the live template);
  - `MatchHud`;
  - `UiScreens`;
  - `Client.UI.InkSplat` (read it, don't change it: ask the lead).

## 2. Who owns what

| Session | Folder | Owns (Studio) |
|---|---|---|
| **lead** (SettingsPlan) | `build/coordinator/` | the facade `Menus.Screens.Settings` (adds `Design == "Final"` → SettingsFinal), `Menus.Model.SettingsMotion` (the tween table, §5 below), the go-live swap / rollback, the full suite, every playtest, the final CHANGES.md |
| **import** | `build/import/` | the Figma frame "FinalSettings · Build" (new; the user's five pages are never edited) and `StarterGui.UI.Drafts.SettingsScreen_Final` with its uploaded pictures |
| **screen** | `build/screen/` | `Menus.Screens.SettingsFinal` (new), `Menus.Model.FinalLayout` (new), `Tests…Menus.SettingsFinal.spec` (new) |
| **rows** | `build/rows/` | `Menus.Model.FinalRows` (new), `Tests…Menus.FinalRows.spec` (new) |
| **ink** | `build/ink/` | `Menus.Model.SettingsInk` (new), `Tests…Menus.SettingsInk.spec` (new) |
| **systems** | `build/systems/` | additive `SettingsConfig` fields (§6) and the small systems behind them, plus their specs |
| **plan** | `reference/final_settings/` (PLAN.md, page/, preview/, videos/) | no Studio at all |

`Menus` = `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus`.
Specs live in `ServerStorage.Tests.Menus` (create them under a plain name with multi_edit, then rename to `X.spec`).

## 3. The template (the import produces it; the screen and rows sessions code against it)

The import builds a Figma frame **"FinalSettings · Build"**: a copy of FinalSettings General `1467:618` with the layers renamed to the names below, plus row prototypes taken from the other pages.
- Imported with `figma-roblox-ui-import --board` into `StarterGui.UI.Drafts.SettingsScreen_Final`.
- ScreenGui attributes: `Design = "Final"`, `DesignWidth = 1920`, `DesignHeight = 1080`, `Figma = "<build frame id> FinalSettings · Build"`, `Note = "..."`.
- Positions are design px of the 1920 × 1080 board; the importer converts them to scale.

```
SettingsScreen_Final            ScreenGui (IgnoreGuiInset true, ZIndexBehavior Sibling)
  Screen                        Frame, full screen
    Background                  ImageLabel: the blue icon-pattern background, covers the whole screen at any aspect (outside Board)
    Board                       Frame: the 1920 x 1080 design board (the --board scaling)
      Fades                     ImageLabel: the pattern fades behind the panel and the rail
      PanelSplats               Frame > TopLeft, TopRight, BottomRight   (ImageLabel each: white splat, ImageColor3 #49F365, Rotation)
      Panel                     ImageLabel: black panel + white rough border + fine halftone corner, ONE picture
      BorderSplat               ImageLabel: the bottom-left splat on the border
      Header                    Frame > Title (TextLabel), Subtitle (TextLabel), Divider (Frame)
      List                      Frame, ClipsDescendants: the list area (x 530..1872, y 286..818 on the board)
        Prototypes              Folder (or invisible Frame) holding one of each row, laid out in the row's own 1342 px width:
          SliderRow             Bg, Title, Desc, Track, Fill, Knob, Value
          ToggleRow             Bg, Title, Desc, Pill, Knob, OnLabel, OffLabel
          PickerRow             Bg, Title, Desc, Option (dark art + Label), OptionSelected (green banner art + Label)
          KeyRow                Bg, Title, Desc, Keycap > Lip, Face, Label
          HeaderRow             Label, Rule, Hint
          PreviewRow            Bg, Title, Desc, PreviewBox   (150 px tall; the crosshair preview box)
      ScrollBar                 Frame (thin bar right of the list)
      Footer                    Frame > Version (TextLabel), Reset (ImageButton > Art, SureArt, Label), Save (ImageButton > Art, Label)
      Back                      ImageButton > Art, Label
      Rail                      Frame > SelectedSplat (ImageLabel), TabGeneral, TabAudio, TabGraphics, TabControls
                                (ImageButton each > Inactive (dark art), Active (green banner art, bold halftone baked in), Label, Arrow)
```

- **Glows:** every green glow (active tab, SAVE, the selected option, ON pill) is its own ImageLabel named `Glow` inside its part, so E2 can tween it.
- **Both tab states exist on every tab** (Inactive and Active art, laid on top of each other); the screen shows one at bind. Tab geometry: inactive 401 × 117.7, active 401 × 144.1, the first tab's top at y 145, gaps ~21–23 px.
- **Board coordinates:**
  - Panel 505.5, 134, 1389.7 × 806.7
  - Rail x 16.8, width 401.4
  - Back 17, 970, 265 × 83
  - Reset 1479, 846, 177 × 56
  - Save 1663, 846, 177 × 56
- **Fonts:** Fredoka becomes FredokaOne (the importer's mapping).
- The importer writes its own README in `build/import/README.md` with the final tree, the image ids and the 11-size check results. Screen / rows can start before it lands: build against these names with a code-built stand-in, then switch to the real template when the import session says "imported".

## 4. Module APIs

### 4.1 `Menus.Model.FinalLayout` (screen session)

- Four tabs `{ Id, Label, Title, Subtitle, Items }`, with Ids `General`, `Audio`, `Graphics`, `Controls`. The labels, titles and subtitles are on the Figma pages.
- Items use the InkShotLayout `Item` shape (`Kind`, `Label`, `Key`, `DeviceKeys`, `Display`, `OnValue`, `OffValue`, `OptionLabels`, `Devices`, `Action`, …), plus:
  - `Kind = "Preview"` (the crosshair preview row);
  - `Desc` (the grey second line);
  - `Hint` for header rows;
  - `Tint` for the R / G / B crosshair sliders (`#ff5c6c`, `#49f365`, `#4d8dff`).
- **Rows and fields** come from PLAN §4 with the ★ picks: the "★ picks applied" section of PLAN.md lists every row per page, in order. Ranges always come from `SettingsLayout` / SettingsConfig; values are shown in game units (D3).
- **Hidden until their systems exist:** Language (D7) and Announcer (D8). Don't list them.
- **Devices:**
  - Aim Mode is keyboard-only; on a pad, Aim Assist replaces it in the same slot.
  - Key binds are hidden on touch (D15).
- **Key binds** use `Shared.Input.KeyBinds` the way InkShotLayout does: 18 binds, with pad glyphs from InputConfig.

### 4.2 `Menus.Screens.SettingsFinal` (screen session)

A `MenuTypes.Screen` built by the facade exactly like SettingsInkShot:
- `SettingsFinal.new(app, parent, gui, screens)`, and `Show / Hide / Layout(size, compact) / Step(dt, now) / DefaultFocus / HandleAdjust(object, dir) / HandleTab(dir) / Destroy`.
- Rows are built at bind from FinalLayout through `FinalRows` and bound through `SettingsBinding`.

It owns:
- the rail, the tab switch, the list and its scrolling, the footer, BACK, the toast;
- the open / close / tab motion (M1, M2, M13, M15) from `SettingsMotion`;
- the console layout (board ×0.92 in the safe area; LB / RB / B / X / Y glyphs; the focus ring M14 / E9);
- the touch layout (D13: rail 208 / 290 px, 72 px rows, steppers, native scroll);
- the SelectedSplat move;
- calling `SettingsInk` at each moment;
- a DevBridge BindableFunction `FinalBridge` in the screen clone (Inspect / Press / Tab / Device override / Freeze) for previews and specs.

Transparency gotcha: `UiScreens.Transitions` own transparency during the screen fade. Read the memory note; fade against live values, set placeholders at bind.

### 4.3 `Menus.Model.FinalRows` (rows session)

`FinalRows.build(kind, prototype, item, binding, ctx) -> View`, where:
- **kind:** `Slider | Toggle | Picker | Stepper | Key | Header | Preview`;
- **ctx:** `{ Ink: SettingsInk?, Motion = SettingsMotion, Device: "Mouse" | "Gamepad" | "Touch", Scale: number, OnFocus: (View) -> (), Sounds: any }`.

`View`:
```
{ Gui: Frame, Height: number, Kind: string, Item: Item,
  Focusables: { GuiObject },
  Step: (self, now: number) -> (),          -- only while something on the row is moving
  Refresh: (self) -> (),                    -- re-read the binding (another screen or the server changed it)
  Activate: (self, object: GuiObject?) -> boolean,     -- click / tap / A
  Adjust: (self, direction: number) -> boolean,        -- left / right / D-pad / stepper arrows
  Hover: (self, on: boolean) -> (),
  ResetToDefault: (self, delay: number) -> (),          -- M12 second press
  Destroy: (self) -> () }
```

It owns every row control's interaction and micro-motion:
- M3–M10;
- E2 glows, E3 pops, E4 listen pulse, E5 deny shake, E7 count-ups, E11 sounds;
- the slider drag;
- the key capture (KeyBinds + KeyBindsController, as SettingsInkShot does: a key already used, reserved keys, the spare, the 5 s timeout);
- the crosshair preview drawing (MatchHud's CrosshairPreview if it exists, else a drawn cross, as SettingsInkShot does).

It calls `ctx.Ink` for I3–I9 (press bursts, hover flicks, toggle burst, picker land, slider plop, rebind land / deny).

### 4.4 `Menus.Model.SettingsInk` (ink session)

The plan's ink moments, on top of `Client.UI.InkSplat` (pure curves + Spray):
- `SettingsInk.new(layer: Frame, opts: { Size = 0.6, Tier: () -> string, Reduced: boolean? }) -> Ink`;
- `ink:Press(target: GuiObject, color: Color3?, drops: number?, size: number?)`;
- `ink:Land(target, color?, opts: { Flash, Fit, Size, SizeH, Preset, Hold, Fade, Drops, Behind })`;
- `ink:Flick(target, color?, n?)`, `ink:Dot(target, color?, n?)`;
- `ink:Toast(toastGui)` (lands like a splat over a flash, then dries);
- `ink:OpenFlash(panel)`;
- `ink:Close()` (the kit's Dry on everything);
- `ink:Step(now)`, `ink:Clear()`, `ink:Destroy()`.

Rules:
- The colours are `INK.green #49F365`, `dark #1F9C3C`, `red #FF3D5E`.
- Splat art: `InkSplat.Art.Splats`.
- Droplet counts: `InkSplat.dropletCount` (graphics tier).
- Nothing steps while idle.

## 5. `Menus.Model.SettingsMotion` (lead writes it first; read-only for everyone else)

The PLAN §5 table as data, plus helpers:
- `SettingsMotion.T.<Moment>` = `{ Time, Style, Dir, Delay, Stagger }` for every M1–M15 line;
- `SettingsMotion.tween(obj, spec, goal, delayExtra?) -> Tween`;
- `SettingsMotion.bump(t)`, the sine bump;
- `SettingsMotion.Fade`, the existing `UIController.UI.Fade` helper (fadeTree).

Until it exists, read the numbers from PLAN §5 and keep them in a local table, with the same names.

## 6. New SettingsConfig fields (systems session; additive only)

| Field | Kind | Default | Range / values | System behind it |
|---|---|---|---|---|
| `HitSounds` | boolean | true | | gates the HitMarker / Headshot cues (AudioController) |
| `MuteInBackground` | boolean | false | | `WindowFocusReleased` ducks Master, `WindowFocused` restores |
| `Shadows` | boolean | true | | client `Lighting.GlobalShadows` |
| `Particles` | enum | "High" | Low, Medium, High | High = today (the quality tier still caps); Medium / Low cap FX further (FXConfig MaxBanks override) |
| `UiScale` | number | 1 | 0.8 – 1.2, step 0.05, shown as 80–120 % | a UIScale multiplier on every HUD / menu ScreenGui (on top of today's viewport fit) |

Also:
- **Show FPS:** draw the counter (`ShowFps` already exists, but nothing draws it).
- **UI Sounds:** `UiVolume` already exists.

The server validates and persists from SettingsConfig: check that DataService accepts the new fields with no other change.

## 7. Done means

- **Template:** `Drafts.SettingsScreen_Final` exists and passes the importer's 11-size checks.
- **Scripts:** SettingsFinal / FinalLayout / FinalRows / SettingsInk / the systems are pushed and verified by checksum. Their specs pass (filtered), and an Edit-mode preview capture shows each page on PC, touch and console.
- **Go-live (lead):**
  - the facade routes `Design = "Final"`;
  - the template becomes `StarterGui.UI.SettingsScreen`, with InkShot parked as `Drafts.SettingsScreen_InkShot` and `rollback.lua` swapping back;
  - the full suite and the live playtests pass (PC, phone emulation, gamepad emulation);
  - CHANGES.md is written and the plan page is updated.
