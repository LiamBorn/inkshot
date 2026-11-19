# Settings (InkShot design): live code map (WIP place, mapped 2026-10-15)

This is a read-only map for planning the new 4-tab Settings screen (GENERAL / CROSSHAIR / CONTROLS / CREDITS). The design
frames are in `../figma/settings{1..4}_*.png`. Nothing in Studio or on disk was changed apart from this file.

**Studio was not reachable.** `list_roblox_studios` returned no connected Studio on all four tries. **Every fact below
comes from local copies, not from the live place.** Each source is the newest copy found on disk. Re-check line numbers
with `script_grep` before editing, because later sessions (for example today's `lobby_hud_v3`) may have changed the files.

| Tag | Local source (newest copy found) | Taken |
|---|---|---|
| **M** | `reference/weapons_redesign/code/mirror/` (full place mirror, 1,345 scripts, `Path.To.Module.lua`) | 2026-10-13 20:24 |
| **GN** | `reference/gameplay_new/code_map/{src,specs,raw}/` (`Path__To__Module.lua`; raw trees incl. `SettingsScreen.tree.txt`) | 2026-10-14 17:02 |
| **IN** | `reference/gameplay_new_live/input/after/` (pushed to live and checksum-verified by gn-input) | 2026-10-14 ~19:00 |
| **EM / ML / SL** | `gameplay_new_live/{emote/after, melee/live_after, slide/after}/` | 2026-10-14 ~19:20 |
| **AD** | `admin_dashboard/build/agents/movement/after/Client.CameraController.lua`, `.../commands/after/Keys.lua` | 2026-10-14 17:16 |
| **EQ** | `equip_frame_v2/build/code/server/` (`TypesPlayer`, `ProfileSchema`, `Migrations`), `equip_frame_v2/build/pull/EquipController.lua` | 2026-10-14 16:53 |
| **LC** | `weapons_redesign/code/new/LobbyController.lua` | 2026-10-13 19:36 (**may be stale**) |
| **HUD** | `gameplay_new_live/code/{MatchHud,GameplayNew}.lua` | 2026-10-14 19:10 |

Short names below: `C.` = `StarterPlayer.StarterPlayerScripts.Client.Controllers.`, `Menus.` = `C.UIController.Menus.`, and
`Sh.` = `ReplicatedStorage.Shared.`. `File:123` is a line in that tag's copy.

---

## A. The live settings screen today

### A1. `StarterGui.UI.SettingsScreen` (GN `raw/SettingsScreen.tree.txt`, 318 nodes)

**ScreenGui:** `Enabled=false` (it is a template), `DisplayOrder 0` (runtime 57), `IgnoreGuiInset=false`.
`ScreenInsets = CoreUISafeInsets` per `settings_live/make_live.lua:26` (not in the tree dump: **unverified live**).

**Attributes:**
- `DesignWidth 1920`, `DesignHeight 1080`
- `Figma = "Splatoon UI / Gameplay HUD / Settings (577:146)"`, `NCD_Id`
- `Note` = "LIVE settings panel (UIController Menus: Screens/Settings -> SettingsDesigner) ..."

The import backup is `StarterGui.UI.Drafts.SettingsScreen_Import` (312 descendants).

| Level 1 | Level 2 | Level 3 / notes |
|---|---|---|
| `Scaler` LocalScript | – | never runs: UiScreens strips scripts from the clone, and UiScale does its job |
| `Screen` Frame (full, AP .5) | `Tabs` Frame (pos .5719/.162, size .5802×.0889, UIAspectRatio) | `ControlsBtn`, `CameraBtn`, `AudioBtn`, `GraphicsBtn`, `AccessibilityBtn` (ImageButtons, each has `Face` → Shine/Bubble/Bubble2/Gloss/GlossDot/Outline/`Title`(Shadow+Text, FitLine)). `CameraBtn.Face` adds `Splatter` + a 2nd UIShadow (= the **selected look**) |
| | `CloseBtn` ImageButton (.9285/.1264) | `Art`, `Icon` |
| | `Heading` Frame (.1362/.1292) | `Splat`, `Label` (Shadow+Text "SETTINGS", 104 px via BigText UIScale) |
| | `List` Frame (.2085/.5426, .3836×.5593) | `Row1`..`Row4` Frames (y .080/.289/.497/.706, h .16); `ResetBtn` ImageButton (.1425/.9205) |
| `Backdrop` Frame (1.6×1.6, Z0, Active) | – | dim behind the panel, (10,8,24) at transparency 0.3 (`settings_live/code/new/backdrop.lua:15-19`; CHANGES says 0.15: **unverified**) |

**Row prototype `List.Row1`:**
- `Card` → `Shine`
- `Card` → `Face`, holding `Title` (Shadow+Text) and `Description` (TextLabel, "Description.....")
- `Card` → `Slider`, holding `Bar` (`Track.Fill`, `Knob`) and `Value` (Shadow+Text)

SettingsDesigner requires all of these (`need`, below). All anchors are 0.5,0.5.

### A2. Open / close code path

1. **Callers.** Every entry point calls `UIController:OpenMenu("Settings")`:
   - GN `C.UIController:292-300` (also `:CloseMenu` 302, `:IsMenuOpen` 309).
   - It goes to `Menus:Open` (M `Menus.lua:1662`), then `dispatch`, then **settings-only mode**.
2. **Settings-only mode.** `Menus._settingsOnly` defaults to `RotationConfig.Enabled` (M `Menus.lua:825`; header 28-33).
   - `dispatchSettingsOnly` (`:303-315`) opens only the "Settings" screen.
   - Closers are `Back`, `Close`, `Resume`, `Home`, `MainMenu` (`:301`).
   - `applySettingsOnly` (`:1148-1170`) shows the screen and turns on the menu key bindings (`bindMenuActions`).
   - The presentation (`:1132-1146`) carries `Backdrop="Pause"`, the Menus overlay dim.
3. **The facade.** `Menus.Screens.Settings` (M, 181 lines):
   - `bound()` (`:43-65`) requires `C.UiScreens` and calls `:Get("SettingsScreen")`.
   - `tryDesigner` (`:68-78`) pcalls `SettingsDesigner.new(app, parent, gui, screens)`.
   - **Fallback:** if there is no bound GUI (specs, no player) or the bind errors, it uses `SettingsClassic.new` (code-built, 636 lines) and warns once (`:83`, `:118`).
   - `upgrade()` (`:111-137`) swaps Classic for the Designer at the next `Show`.
   - `Gui` = the designer ScreenGui; `Menus.isOurs` (`Menus.lua:207-218`) counts selections inside `current.Gui` as the menu's own.
   - `Kind()` returns "Designer" or "Classic" (`:177`).
4. **`Menus.Screens.SettingsDesigner`** (M, 731 lines):
   - `new` (`:477-635`): errors if the clone already has the `SettingsBound` attribute (`:478`).
     - It needs `Screen.Tabs`, `Screen.List`, `Screen.CloseBtn`, `List.ResetBtn` and `List.Row1` with its 5 paths (`:481-489`).
     - It needs **one `Tabs.<GroupId>Btn` per SettingsLayout group** (`:490-495`).
     - It copies `ControlsBtn.Face` (the normal look) and `CameraBtn.Face` (the selected look) (`:497-500`).
     - It records the `Row1..RowN` slot positions, then destroys them (`:502-512`).
   - `Show` (`:640-655`): `Settings:Refresh`, `paintRow`, `selectTab`, `applyCompact`, then `screens:Show("SettingsScreen", {Select = DefaultFocus on Gamepad})`.
   - `Hide` (`:657-666`): `screens:Hide`.
   - Rows (`buildRow` `:315-411`): the prototype is cloned and named after the row Key, plus an invisible `Hit` TextButton (Z0, Selectable, NextSelectionLeft/Right = itself).
     - Sliders drag through `DragArea` → `Settings:SetFraction` (`:276-300`).
     - Toggle and Choice rows get pills built from the tab faces (`pillFace` `:157`).
   - Tabs: `selectTab` (`:426-475`) shows only the rows the device can use and re-flows the slots. RESET moves down with the rows.
   - Close = `app.Back()` (`:595-599`).
   - RESET = `Settings:ResetGroup(groupId, isRowShown)`, then toast "Defaults restored" / "Already on the defaults" (`:600-609`).
   - It listens to `RowChanged`, `app.DeviceChanged` and AbsoluteSize (`:611-630`).
5. **App object** (`Menus.lua buildApp :673`):
   - `Settings = self._binding` (a SettingsBinding over SettingsController, `:784`);
   - `Studio` (`:684`, `RunService:IsStudio()` from UIController `:116`);
   - `GetDevice`, `DeviceChanged`, `Back`, `Toast`, `Cue`.

### A3. What opens it

| Input | Where |
|---|---|
| **K** (toggle) / **gamepad Start** (open only; it passes on, so Roblox's menu may also open) | GN `LobbyController.InputRouting:38` (`Settings = {K, ButtonStart}`). `allowed` (`:55-58`) allows it unless the lobby is Busy. LC CAS `Inkwave.Lobby` priority **3050** (`:136-137`, `bindInput :2038-2046`). `onAction` sends Start to `openSettings(false)` (`:2027-2033`). `runAction` sends K to `openSettings(true)` (`:2013-2014`). `openSettings` (`:932-947`) toggles through UIController. Per the InputRouting header, this works in the lobby and in a round. |
| Lobby gear | `LobbyScreen.Screen.LobbySettingsBtn` (GN `raw/UI.screens_2levels.txt:132`, pos .7437/.1019). LC `:1808` finds it. |
| HUD "Settings [K]" row | HUD `GameplayNew.lua:723` `bindKey("Controls.SettingsBtn","Settings","Settings")` → `MatchHud.lua:708-713` `ui:OpenMenu("Settings")` |
| Touch SETTINGS | IN `MobileController.lua:511-520` `openSettings`; `:614` `SettingsButton.Activated` |
| HUD key-cap text | IN `KeyHints.lua:27`: fallback `Settings = K / MENU` |

While the panel is open, LC sets the InputController context to **"Menu"** (`:745`; it polls `IsMenuOpen` at `:2085-2089`). The
lobby keys are off then (`InputRouting.allowed`, `SettingsOpen`).

### A4. ScreenPolicy and UiScreens

- **Layer** `Settings = {DisplayOrder 57, Exclusive=false, FreeCursor=true, Modal=true}`: GN `UiScreens.ScreenPolicy:78`. It sits over Results 47-52, the Toast 55 and the menu dim 56, and under Transition 70.
- **Rule** `SettingsScreen = {Layer "Settings", Order 0, Transition "Pop", OpenSound=false, CloseSound=false, OpenWipe=true}`: `:108`. The sounds are false because the Menus facade plays its own cues.
- **Transition timings:** Pop In 0.24 / Out 0.16 (`:121`). Reduced motion turns Pop into Fade, but Reduce Motion is ignored game-wide (HonorReducedMotion attribute).
- **`UiScreens`** (GN, 799 lines):
  - It clones each template once, script-free, into PlayerGui. Modal layers get `SelectionGroup=true` on their root frames (`:220-226`).
  - FreeCursor runs `InputController:SetCursorFree("UiScreens", …)` (`:146-155`).
  - `Show(name, {Select, Wipe, OnReveal…})` (`:435`) plays the **OpenWipe** when `rule.OpenWipe` is set and no Transition was asked for (`:486-493`).
  - `Hide` (`:404`) has no wipe.
  - Buttons are adopted by UiFx (states, drips, sounds, pad ring), except those named `UiFxHitArea` (`:108`).
- **OpenWipe** (GN `UiScreens.OpenWipe`, header 24-28) has live attributes `Enabled` (rollback), `Style` "Full"/"Reveal" and `Hold` 0.35.
- **Registry:** AD `Keys.lua:258`, `UiScreens.SettingsScreen = "SettingsScreen"`. There are 21 registered screens.

---

## B. Settings data model

### B1. `Sh.Config.SettingsConfig` (M, 48 lines; `Version = 1`)

| Field | Kind | Range | Default | Line | Applied by (client) |
|---|---|---|---|---|---|
| MouseSensitivity | number | 0.2–3 | 1 | 29 | InputProcessor `:644` (×0.120321°/px) |
| GamepadSensitivity | number | 0.2–3 | 1 | 30 | InputProcessor `:707` |
| TouchSensitivity | number | 0.2–3 | 1 | 31 | InputProcessor `:674` |
| InvertY | boolean | – | false | 32 | InputProcessor `:357` |
| FieldOfView | number | 65–100 (**horizontal°, Hor+**) | 82 | 33 | CameraController `:654-658` |
| ToggleSquid | boolean | – | false | 34 | InputProcessor `isToggle :137` |
| AimAssist | boolean | – | true | 35 | CameraController `:452` (pad / touch only) |
| CameraShake | number | 0–1 | 1 | 36 | CameraController `:681` |
| MasterVolume | number | 0–1 | 0.8 | 37 | AudioController bus Master |
| MusicVolume | number | 0–1 | 0.6 | 38 | bus Music |
| SfxVolume | number | 0–1 | 0.85 | 39 | bus SFX |
| UiVolume | number | 0–1 | 0.85 | 40 | bus UI |
| GraphicsQuality | enum | Auto/Low/Medium/High | Auto | 41 | PaintRenderer, DiagnosticsController, FXController |
| ShowFps | boolean | – | false | 42 | DiagnosticsController |
| ColorblindInks | boolean | – | false | 43 | CharacterVisual / FX (InkPalette) |
| OnboardingDone | boolean, **Hidden** | – | false | 44 | Menus onboarding (never a row) |
| CameraView | enum | Third/First | Third | 46 | CameraController `:523` via `FirstPerson.allowedView` |

`FieldSpec` (`:17-24`) supports **only** `number | boolean | enum`. Nothing can hold a table, so key binds don't fit.

### B2. `Menus.Model.SettingsLayout` (M, 352 lines): groups and rows

`GROUP_SPECS` is at `:72-168`. The row kind comes from the field: number → **Slider**, boolean → **Toggle**, enum → **Choice** (`:173`).
Slider formats are Multiplier (step 0.05, "1.00x"), Percent (0.05, "85%") and Degrees (1, "82°") (`:66-70`, `format :302-318`).

| Group (tab) | Rows (Key: label) |
|---|---|
| Controls | MouseSensitivity (Devices KBM), GamepadSensitivity (Gamepad), TouchSensitivity (Touch), AimAssist (Gamepad+Touch, **HideOnOtherDevices**) |
| Camera | CameraView ("3RD PERSON"/"1ST PERSON", **StudioOnly** = `CameraConfig.FirstPerson.StudioOnly`, which is true), FieldOfView (Degrees), InvertY |
| Audio | MasterVolume, MusicVolume, SfxVolume ("Effects"), UiVolume ("Interface"): all Percent |
| Graphics | GraphicsQuality (AUTO/LOW/MEDIUM/HIGH), ShowFps |
| Accessibility | ToggleSquid, CameraShake (Percent), ColorblindInks (Optional) |

Helpers:
- `isRowShown(row, device, studio)` (`:328-339`) and `shownRows` (`:342`);
- `knownKeys`, `findRow`;
- `fraction`, `snap`, `valueAt`, `nudge`, `cycle`.

### B3. How a change is applied and saved

1. **The UI** calls `app.Settings` = `Menus.Model.SettingsBinding` (M, 217 lines).
   - `SetValue`, `SetFraction`, `Nudge`, `Toggle` and `Cycle` all run `setValue` (`:78-102`).
   - `setValue` sanitizes against the row, snaps to the step, then calls `source:Set` and reads the stored value back to fire `RowChanged`.
   - `ResetGroup(groupId, shown?)` (`:165-180`). **There is no single-row reset and no reset-all** (the design needs both; `setValue(key, row.Default)` does it).
2. **`C.SettingsController`** (GN, 152 lines).
   - `Set` (`:121-133`): client `SettingsSchema.sanitizeValue` (M `:54-78`: clamps numbers, rejects wrong types) → `store` → `Changed:Fire(key, value)` → marks the key unsent → `scheduleSave`.
   - Saving is debounced by `SAVE_DEBOUNCE = 1` s (`:35`). `flushSave` (`:59-70`) fires **`RequestSaveSettings`** with the full table of known keys, and only once the profile has arrived.
   - Server sync: `PlayerDataSync` → `onPlayerDataSync` (`:79-94`) applies the profile Settings, except keys still unsent.
3. **The remote:** `RequestSaveSettings = c2s("SaveSettingsRequest","DataService", burst 3, 1/s)` (SL `Remotes.lua:68`).
   - It is on the anti-cheat Ignore allow-list (M `SecurityConfig:286`).
   - RemoteFuzz template: EM `QA.Integration.RemoteFuzz.spec:147-161`.
4. **Server.** `DataService` runs `Net.Server.SetValidator(…, SettingsSchema.validateRequest)` (M `:232`), then `onSaveSettings` (`:168-190`).
   - `SettingsSchema.sanitize` (M `DataService.SettingsSchema:122-140`) handles bad payloads: `ReportViolation("Data.Settings","Low")` plus a re-sync.
   - Otherwise it writes `profile.Settings = settings`.
   - `validateRequest` (`:38-50`) is built from the fields:
     - numbers must be finite;
     - enums must be `oneOf` and at most **16 chars**;
     - unknown keys are rejected (`Schema.table`).
   - Range clamping happens in `sanitize`.
5. **Profile.**
   - `ProfileSchema` (EQ) defaults (`:350`) and `reconcile` on load (`:963`): a missing or invalid field gets its default, numbers are clamped, unknown fields are dropped.
   - `isValid` (`:1428`) requires `Settings.Version == SettingsConfig.Version`.
   - Profile schema is **v11** (EQ `Migrations:68`). Settings changes do **not** need a profile migration, because reconcile repairs field by field.
   - The type is EQ `Types.Player.PlayerSettings :20-40` (must list every field).
6. `MatchmakingService.SettingsRules` (+ `Social/SettingsRules.spec`) covers **custom-lobby match settings** (mode, map, duration). It is **unrelated** to player settings.

### B4. The design's settings vs what exists

| Design row | Design range / default | Exists today? | Today's name / range / default |
|---|---|---|---|
| Camera Sensitivity | 0–2, 1 | **yes** (rename / re-range) | `MouseSensitivity` 0.2–3, 1. The design may mean all devices: Gamepad and Touch each have their own field. |
| Aiming Sensitivity | 0–2, 1 | **NEW** | – (ADS look speed is auto-matched by `Zoom.LookMatch = 1`) |
| Third Person Camera OFF/ON | toggle | **partly** | `CameraView` enum Third/First. Third (= ON) is the default. **Studio-only**: live games are forced to Third by `FirstPerson.allowedView`. |
| Field of View | 60–90, shows 70 | **yes, different units** | `FieldOfView` = **horizontal** 65–100, default 82 (≈52° vertical at 16:9). 70 is Roblox's vertical default. Vertical 60/70/90 = horizontal 91.5/102.4/121.3. **Decision needed.** |
| Aiming FOV Scale | 0–1, 1 | **NEW** | – (each gun's `Zoom.FovKick`, −10 to −40) |
| Toggle Aim OFF/ON | toggle | **NEW** | – (RMB always holds; the pad L3 and touch already toggle) |
| AUDIO Weapons | 0–2, 1 | **NEW** | no Weapons bus. Shots share `SfxVolume` (0–1, 0.85). |
| AUDIO Movement | 0–2, 1 | **NEW** | no Movement bus. Same SFX bus. |
| AUDIO Music | 0–2, 1 | **yes** (re-range) | `MusicVolume` 0–1, 0.6 |
| Crosshair: Dot / Bar Thickness / Bar Length | 0–10 (3) / 0–10 (3) / 0–30 (9) | **NEW** | config constants only (B5) |
| Crosshair: Red / Green / Blue | 0–255 | **NEW** | config `Look.White` |
| Crosshair: Stroke Enabled / Stroke Transparency | toggle / 0–1 | **NEW** | config `Look.Outline*` |
| CONTROLS key binds (primary + secondary) | – | **NEW** (no remap system) | see D |
| CREDITS | static | **exists as a screen** | M `Menus.Screens.Credits` (207 lines): sections and the **INKWAVE MIT license notice**, which must stay |

**Existing settings the design leaves out** (decide: keep hidden, add rows, or drop):
- MasterVolume, SfxVolume, UiVolume;
- Gamepad / TouchSensitivity, AimAssist, InvertY;
- GraphicsQuality, ShowFps;
- ToggleSquid, CameraShake, ColorblindInks.

Drop a field only after checking its consumers and specs (E).

---

## C. Where each NEW setting hooks in

- **Camera Sensitivity.**
  - IN `InputProcessor:644` (mouse), `:674` (touch), `:707` (pad), fed by `InputController.applySettings :275-284`.
  - The listener (`:445-449`) reacts only to the keys in `INPUT_SETTING_KEYS` (`:114-120`): a new key must be added there and to `ProcessorSettings` (`:63-69`, `SetSettings :411-420`).
- **Aiming Sensitivity.**
  - ADS look speed is `CameraController:SetLookScale("Zoom", scale)`, set by ML `WeaponController.applyPresentation:785-791`, where `look = CameraController:GetZoomLookScale(zoomParams.FovKick)` (AD `:935-942`, FOV-matched; `CameraConfig.Zoom.LookMatch=1`, EM `:154-157`).
  - The scales are multiplied and smoothed (AD `:617-621`) and applied to the look delta at `:475`.
  - **Hook:** multiply `look` by the setting at ML `:787`.
  - Caveat: CharacterVisualController only checks `GetLookScale("Zoom") ~= nil` (ML `:994`, ViewGun ADS pose), so scaling the value is safe.
- **Third Person Camera.**
  - AD `CameraController:522-523`, `FirstPerson.allowedView(GetValue("CameraView"), IS_STUDIO)`. M `FirstPerson:91-96` returns Third when `StudioOnly`.
  - The row is hidden by `SettingsLayout:122` StudioOnly.
  - Exposing it live means `CameraConfig.FirstPerson.StudioOnly=false` (EM `:316`) and checking FP in live games: the FP gun, ViewGun, and the `SettingsVisibility` spec. The design text warns that "BR / Ranked are always first person"; that does not apply here.
- **FOV.**
  - AD `:654-659`: `horizontalToVerticalFov(FieldOfView, 16/9)` + kicks (`KickToVertical 0.8`), clamped to vertical 1–120 (EM `Fov :126-148`).
  - First person adds `FovExtra 38`°, capped at horizontal 125 (EM `:324-325`, M `FirstPerson.fov:131-134`).
  - `GetZoomLookScale` also reads the setting (`:937`).
  - Switching to a vertical-degrees setting means changing those two reads and migrating the stored horizontal values; reconcile only clamps.
- **Aiming FOV Scale.**
  - The zoom FOV is the gun's `Zoom.FovKick`: M `WeaponConfig` `:242` −18, `:298` −14, `:442` −40 (sniper), `:503` −10, `:560` −26, `:629` −16.
  - It is merged in M `WeaponClient.GetCameraEffects:439-449` (`Zoom.CameraEffects` / `Zoom.Combine`, `Zoom:84,93`) and sent by ML `WeaponController:773-777` → `SetFovKick("Weapon", fov)`.
  - **Hook:** scale the zoom part at ML `:773`, and pass the scaled kick to `GetZoomLookScale` at `:787` so the look speed stays matched.
  - This is camera only: the server's zoom accuracy (`Zoom.Factor` / SpreadScale) is unaffected. Sniper charge zoom (`SetFovKick("Charge")`) is a separate key.
- **Toggle Aim.**
  - RMB = `Zoom` (Hold) with `ToggleOn = {Gamepad=true, Touch=true}` (IN `InputConfig:280-287`). KBM always holds (header `:21-23`).
  - The latch decision is IN `InputProcessor.isLatchSource:143-152` (pad / virtual sources only). `isToggle:137` is Squid-only (`TOGGLEABLE_ACTION="Squid"` `:113`).
  - **Hook:** a processor setting (like ToggleSquid) that lets mouse sources latch Zoom.
  - The zoom is read in ML `WeaponController.syncZoom:1507-1518` (`IsDown("Zoom")` in Gameplay; `Unlatch` when it can't zoom).
  - Specs: `InputCamera/ZoomInput` "holds with the right mouse button" / "toggles with left-stick clicks and touch taps".
- **Audio categories.**
  - All sound goes through `C.AudioController` (M). Buses are SoundGroups `SoundService.InkAudio.Master` > `SFX` / `UI` / `Music` (`buildInstances :252-264`; SFX has a "Glue" compressor). The voice's bus is set at `:316`.
  - `SETTING_KEYS = {MasterVolume, SfxVolume, MusicVolume, UiVolume}` (`:126`). They are read in `readVolumes :241-250` and `Start` Changed `:1162-1173`, then `refreshBuses :230-239` runs `AudioMath.busVolumes` (M `AudioMath:78-91`: taper v^1.5 × `BusGains {Master 1, SFX 1, UI 0.9, Music 0.6}`; `AudioConfig:289-293`).
  - **There is no Weapons/Movement split.** M `AudioConfig` `BusName = "SFX"|"UI"|"Music"` (`:25`).
    - Weapon cues: `CUES :157-186` (Shoot*, Blaster*, Charger*, Roller, Slosh, Splatling, EmptyClick, WeaponSwitch, Reload*).
    - Movement cues: `:206-217` (SquidIn/Out, SwimSplash, Swim/ClimbLoop, Jump, Land, StepDry/Ink/Enemy, EnemyInkSizzle).
    - Bombs / specials (`:195-204`) and paint (`:188-193`) are also SFX.
  - Music cues are at `:276-282` (MusicBattle/Final/Lobby), picked by `AudioController.MusicDirector`.
  - **Hook:** add buses "Weapons" and "Movement" (children of Master), set `Bus` per cue, and extend `busVolumes`, `SETTING_KEYS` and the AudioMath spec. A 0–2 range is fine for SoundGroup.Volume (max 10).
  - The fallback `Menus.MenuSounds` (own SoundGroup `InkMenuSfx` 0.68, `:39`) is used only without AudioController.
- **Crosshair.**
  - GN `UIController.MatchHud.Screens.CrosshairRig` (931 lines) is built by GameplayScreen (GN `:1101-1102`) unless `Screen.Crosshair` has `CrosshairStyle="Classic"` (the rollback).
  - Six per-class styles in GN `Sh.Config.CrosshairConfig.Styles :24-38`:
    - Rifle `Len 8, Width 2.7, Dot 2.7, Rest 25`;
    - Pistol `Len 6`;
    - SMG arcs, Sniper brackets, Explosive ring, Shotgun ring.
  - `Look` (`:122-130`): White, Outline navy `(14,22,32)` with `OutlineTransparency 0.2` and `OutlineWidth 1.4`, Hostile, Red, Gold.
  - Drawing:
    - every part is a navy "Back" Frame plus a white "Front" Frame (`newSeg :417-419`, `newRing :426-438`);
    - `stroke(seg,d,x,y,len,w,…)` `:591-599`: Back = `+2×OutlineWidth`, transparency from `OutlineTransparency`;
    - `dot` `:601-603`;
    - `drawStyle` `:656-` (Cross: `st.Len`, `st.Width`, `st.Dot`);
    - base colour `LOOK.White:Lerp(LOOK.Hostile, s.Hostile)` at **`:836`** in `Render :811`.
  - **Hooks:**
    - Dot / Bar Thickness / Bar Length → `st.Dot` / `st.Width` / `st.Len`. Only Cross styles have Len; decide whether the settings override every class or only Rifle and Pistol.
    - RGB → the `:836` base colour (keep the hostile / red lerps).
    - Stroke enabled / transparency → the Back parts' transparency in `stroke`, `ring`, `dot`.
  - **Preview:** `CrosshairRig.new(anyGuiObject)` works on a detached frame (spec "CrosshairRig on a detached frame"), so the info panel can host a live rig (`Step` / `Render`).
  - Spec: `Hud/CrosshairRig` (753 lines) pins config values and rig behaviour.

---

## D. Key bindings

### D1. System facts

- **There is no rebinding or remap system**, no saved binds, and no Settings field for binds.
- `Sh.Config.InputConfig` (IN, 488 lines) is `Immutable.deepFreeze`d.
  - `InputBindings` (IN, 333 lines) builds static maps **once at module load** (`:139-188`).
  - The load-time conflict check `claim` (`:103-130`) **errors** when two actions share an input in a context that enables both. Exceptions: KeyGroups gates, and pad LongPress pairs.
- `InputController` (IN, 578 lines) binds every action through **ContextActionService** at `InputConfig.ActionPriority = 3000` (`InputConfig:425`; `bindAction :334-339`, `bindActions :341-352`).
  - Thumbsticks and triggers are read from UserInputService.
  - Pure state lives in `InputProcessor` (contexts Gameplay / Map / Menu / Disabled: `InputConfig:346-420`).
- Hard-coded keys read **outside** InputConfig through UserInputService:
  - **Tab** (HUD `MatchHud:1983`), **L** (`:1134-1140`), **Left Alt** (IN `InputController:234`);
  - admin `\` and `]` (AdminController / AdminDashboardConfig `Key = RightBracket`).
- Lobby keys (CAS 3050): GN `InputRouting:32-39`. F Deploy, Backspace/B Back, Q/E/LB/RB tabs, R/Y Skin, K/Start Settings.
- Equip frame CAS **3100** (EQ `EquipController:294-333`): 1-4, Q/E, LB/RB, X, Backspace/B.
- Settings panel (Menus CAS **3100**, M `Menus:1344-1374`, while open):
  - Backspace/ButtonB = Back; Q/E/LB/RB = tabs; Left/Right/DPadL/R = adjust; Up/Down/Return/KeypadEnter = navigate.
  - **A "press a key" capture must sink these first, or pressing Q switches tabs.**
- Prompts:
  - `Sh.Input.Glyphs` (IN) is built from InputConfig at load (`Glyphs.Actions :251`). `ForKeyCode :448` names any key.
  - `MatchHud.KeyHints` (IN `:25-37` fallbacks), `HudKeycaps`, `InputRouting.keyText` and touch Glyphs all read static bindings, so rebinding needs a refresh path.
- Rollback switch: InputConfig attribute `GameplayNewInput=false` (`:58`) restores the pre-10-14 binds on the next join.

### D2. Current keys (IN `InputConfig.lua` unless noted). The caller's list is confirmed, with additions.

| Action | Keyboard / mouse | Gamepad | Line |
|---|---|---|---|
| Fire | **LMB** | RT (trigger) | 85-92 |
| Squid (hold) | **LeftShift**, RightShift | LT | 93-100 |
| Jump | **Space** | A | 101-107 |
| SubWeapon (grenade) | **G** | **B** | 111-117 |
| Special | **4** (Gameplay only, KeyGroups "Slot") + **Q** | Y | 120-127 |
| Map (hold) | **M** | View/Select | 128-137 |
| SuperJump1-9 / 0 (held map only) | 1-9 / 0 | d-pad ←↑→ / ↓ | 140-220 |
| Slot1-3 | **1 / 2 / 3** | d-pad ← ↑ → | 224-250 |
| SlotNext / Prev | mouse wheel (InputController) | RB / – | 251-269 |
| Reload | **R** | X | 270-276 |
| Zoom (ADS) | **RMB** (hold) | L3 (toggle) | 280-287 |
| Inspect | **V** | d-pad ↓ tap | 292-298 |
| Emote (wheel) | **B** | d-pad ↓ hold 0.3 s | 305-312 |
| Slide | **C** | LB | 313-319 |
| Melee (quick) | **F** | R3 | 320-326 |
| Move | WASD + arrows | left stick | 330-339 |
| Leaderboard (hold) | **Tab** | – | HUD `MatchHud:1983` |
| Lobby | **L** | – | HUD `MatchHud:1138` |
| Settings | **K** | Start | GN `InputRouting:38` |
| Free cursor (hold) | **Left Alt** | – | IN `InputController:234` |

### D3. The design's Controls rows mapped, and the conflicts

- **Shoot** = Fire (LMB). **Reload** = R. **Melee** = F. **Inspect** = V. **Crouch/Slide** = Slide (C).
  - There is no crouch, and **LeftControl is unbound** (free to use as a secondary).
- **Aim** = Zoom (RMB). Zoom has `Keys = {}` today, so a key secondary is new.
- ⚠ **Aim secondary Q** collides with **Special Q** (`:123`). In Gameplay, InputBindings `claim` would **error at load**.
  - Q is also Menus TabPrev, Lobby TabPrev and the Equip frame tab key.
- ⚠ **Drop = B**: **no drop-weapon action or system exists** (no weapon pickups). Keyboard **B is the Emote wheel** (`:308`).
  - Pad ButtonB is the grenade and Menus Back.
- ⚠ **Interact** (info panel: "chests or dropped weapons"): **no interact action exists**. There are no ProximityPrompts; crates open through the UI.
- **EQUIPMENT rows** could cover: Slots 1-3, Special (4/Q), Grenade (G), Map (M), Emote (B), Squid (LeftShift), Jump (Space).
  - Tab, L, K and Alt are not InputConfig actions: rebinding them needs their readers changed.

### D4. What a rebind system would touch

1. **Storage.** Either a new SettingsConfig Kind (a table), which changes:
   - `FieldSpec`, both SettingsSchemas, `validateRequest` (the `Schema.table` shape), `reconcile`, `isValid`, `Types.Player`, RemoteFuzz;
   - or a separate profile field plus a new c2s remote. A new remote also needs a RemoteFuzz TEMPLATES entry, NoClientDamage naming rules and the SecurityConfig Ignore list.
2. **Runtime.** `InputBindings` must rebuild from overrides and keep the conflict check as a soft check rather than an error. InputController must unbind and rebind CAS (`Inkwave.<Action>`). Glyphs, KeyHints and HUD keycaps must refresh.
3. **Specs** that pin keys: CrossPlatform/Coverage, CrossPlatform/Glyphs ("matches the INKWAVE keys"), Hud/HudText, InputCamera/InputProcessor, Weapons/InspectGate, CrossPlatform/TouchParity, Lobby/PreviewInput (InputRouting keys).

---

## E. Specs touching settings, menus, input and the crosshair

All are in `ServerStorage.Tests.*`. Names contain dots, so read them with `script_grep`.

| Spec | Pins |
|---|---|
| `Menus/SettingsDesigner` (M, 267 lines) | Template contract: `Tabs.<Group>Btn` for every group, `CloseBtn`, `List.ResetBtn`, `List.Row1..4`, the 5 row paths (`:103-129`). One row per option, centre anchors, Camera view pills, slider / toggle editing, tabs, RESET, links, "binds a clone only once", Classic fallback without a player. |
| `Menus/SettingsBinding` (M, 285 lines) | Every field has exactly one row. Group ids are **exactly** `{Controls, Camera, Audio, Graphics, Accessibility}` (`:114-129`). Kinds, ranges and defaults come from config; slider maths, formats, ResetGroup. |
| `Menus/SettingsVisibility` (M, 290 lines) | Aim assist only on pad / touch; Camera view Studio-only (FOV takes the first slot); empty tabs hide and Q/E skip them; RESET skips hidden rows (Designer + Classic). |
| `InputCamera/Settings` (M, 168 lines) | `CONTRACT_KEYS` = exactly the 17 keys + Version (`:14-33`). Defaults FOV 82, volumes 0.8/0.6/0.85, etc. (`:61-77`). Clamps. |
| `Data/Settings` (M, 120 lines) | Server defaults (same values, `:13-30`), sanitize, reconcile. |
| `Data/NetValidators` | `RequestSaveSettings` schema; `FieldOfView 400` clamps to **100** (`:19-22`). |
| `QA/Integration/RemoteFuzz` (EM) | `RequestSaveSettings` field list (`:147-161`). |
| `Menus/MenusSmoke` | SettingsClassic has one row button per field; FOV nudge 82 → **83** (`:244-263`). |
| `Menus/UiVolume`, `Menus/ColorblindInks`, `Menus/OnboardingFlag` | Those fields: range, default, AUDIO row, Hidden. |
| `AudioFX/AudioMath` | `busVolumes` with the defaults {0.8, 0.85, 0.6}, nested buses. |
| `InputCamera/FirstPerson` | The `CameraView` field (Third/First). |
| `UIKit/UiScreens` (GN) | **21** screens (`:32-38`). The quest banner sits below SettingsScreen (`:79-83`). |
| `UIKit/Contracts` (GN `:255-258`, 21), `UIKit/Integration/UiTemplatesLive` (GN `:62`, ≥21), `Core/Contracts` | The screen count and registry. |
| `UIKit/OpenWipe` | `SettingsScreen` is in the OpenWipe screen list (`:66`). |
| `CrossPlatform/Coverage`, `CrossPlatform/Glyphs`, `CrossPlatform/TouchParity`, `Hud/HudText`, `InputCamera/InputProcessor`, `Weapons/InspectGate` (IN after) | Keys and glyphs per action. |
| `InputCamera/ZoomInput`, `Weapons/Zoom`, `Weapons/Integration/ZoomLive` | RMB holds; pad / touch toggle; zoom camera kick. |
| `Lobby/PreviewInput` | InputRouting maps "K / Start settings" (`:204`). |
| `Hud/CrosshairRig` (HUD `code/specs`, 753 lines) | Config values, rig parts, tilt, bloom, the GameplayScreen-with-rig path. |
| `Social/SettingsRules` | Match settings only: **not affected**. |

---

## F. What a redesign must not break

1. **The facade contract.**
   - `Menus.Screens.Settings` must keep `Id="Settings"`, `Root`, `Gui`, `Show`, `Hide`, `Layout`, `Step`, `DefaultFocus`, `HandleAdjust`, `HandleTab` and `Destroy`.
   - Menus routes Back, Tabs (Q/E/LB/RB), Adjust (←/→) and Nav to it (`Menus:1274-1327`).
   - `Gui` must be set so `isOurs` treats pad / keyboard focus as the menu's.
2. **The Classic fallback.** A template the binder can't read must not leave players without settings. Keep `tryDesigner` and the warning, and keep the `SettingsBound` guard.
3. **Gamepad focus.**
   - Tabs and Close are chained left/right with `Kit.chain` and lead down to the first row.
   - Rows chain to RESET. Row `Hit` has NextSelectionLeft/Right = itself, so ←/→ adjust.
   - Show passes `Select = DefaultFocus` on Gamepad.
   - The Modal `SelectionGroup` is on the root frames.
   - LB/RB switch tabs, and empty tabs are skipped.
4. **Phones.**
   - `COMPACT_FACTOR = 0.45` (`SettingsDesigner:53`, `UiScale.FactorOf`): descriptions hide and titles centre.
   - The new info panel and scrolling list need their own phone rule.
   - A ScrollingFrame's `CanvasSize` scale is relative to its parent.
5. **Fades own transparency.** At runtime write only Visible, Text, Position, Size and Color (`SettingsDesigner:32`).
6. **The layer.** Keep `ScreenInsets = CoreUISafeInsets`, the template `Backdrop` (full-bleed, Active, Z0), the Menus "Pause" dim, DisplayOrder 57 (over results and the quest toast), FreeCursor and Modal.
7. **OpenWipe on open** (`ScreenPolicy:108`, rollback `OpenWipe.Enabled`). There is no wipe on close (Back).
8. **Device-aware rows.**
   - Aim assist is hidden for KBM.
   - CameraView is StudioOnly unless that is deliberately changed.
   - Rows re-flow on `DeviceChanged`.
   - RESET touches only the shown rows.
9. **Persistence.**
   - Every new field goes in SettingsConfig, `Types.Player.PlayerSettings`, both schema and Settings specs, RemoteFuzz, and `CONTRACT_KEYS`.
   - Keep the request small: burst 3, 1/s, a 1 s debounce, enums ≤ 16 chars.
   - Changing a range clamps stored values silently. Changing FOV units needs a value conversion.
10. **The screen count.** Replacing SettingsScreen in place keeps 21. Adding a new registered screen changes UiScreens, Contracts and UiTemplatesLive.
11. **Lobby / HUD hooks.**
    - K toggles and Start only opens.
    - The lobby sets the Menu context while the panel is open.
    - Touch SETTINGS, the HUD "Settings [K]" row, the lobby gear and the Menus `DevBridge` (`Menus:1788`, used by playtests) must keep working.
12. **Credits.** The existing `Menus.Screens.Credits` text includes the INKWAVE MIT notice, which must ship. The IP-safe plan may rename branding ("INKSHOT").
13. **Live vs Studio.** Reduce Motion is ignored game-wide, and the Studio-only first person stays unless the user decides otherwise.
