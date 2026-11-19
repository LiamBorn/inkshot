# InkShot Settings build: contract between the parallel sessions (2026-10-15)

Plan: `reference/settings_inkshot/PLAN.md` (all ★ decisions). Code map: `reference/settings_inkshot/code_map/MAP.md`
(built from 10-13/14 local mirrors: re-check every line live with `script_grep` / `script_read` before editing).
Studio sharing rules: `LIVE_RULES.md` in this folder.

## Who owns what

| Session | Owns | Writes to |
|---|---|---|
| **coordinator** (the "Splatoon Settings UI plan" chat) | SettingsConfig / Types.Player / SettingsLayout (DONE, below), the Figma Build frame, the import, the new binder `Menus.Screens.SettingsInkShot` + `SettingsMotion` + `Menus.Model.InkShotLayout`, the template swap, the full suite, the playtests | `build/coordinator/` |
| **settings-zoom** | AimSensitivity, AimFovScale, ToggleAim in the zoom / camera / input code | `build/zoom/` |
| **settings-audio** | WeaponsVolume, MovementVolume: two new buses + cue mapping | `build/audio/` |
| **settings-crosshair** | Crosshair* settings in CrosshairRig + a preview API for the panel | `build/crosshair/` |
| **settings-rebind** | key rebinding: storage, remote, runtime rebind, key-hint refresh, capture API | `build/rebind/` |

Each session keeps `before/` and `after/` copies of every script it changes, with checksums `(h*31+byte) mod 2^32`,
and writes `CHANGES.md` (what changed, why, checksums, rollback, specs run, live checks owed).

## Settings fields (ADDED by the coordinator at 2026-10-15; don't edit these files)

`ReplicatedStorage.Shared.Config.SettingsConfig`, `Shared.Types.Player.PlayerSettings`, the old
`Menus.Model.SettingsLayout` (rows added so today's panel still lists every field) and the
`InputCamera/Settings.spec` CONTRACT_KEYS. Read them through `SettingsController:GetValue(key)` and its
`Changed(key, value)` signal like the existing settings.

| Field | Kind | Range | Default | Owner session |
|---|---|---|---|---|
| AimSensitivity | number | 0.2–3 | 1 | zoom: multiplies the zoom look scale (×, on top of the device sensitivity) |
| AimFovScale | number | 0–1 | 1 | zoom: scales each gun's zoom FOV kick (0 = no zoom); the matched look speed must use the scaled kick |
| ToggleAim | boolean | – | false | zoom: true = mouse right click latches Zoom (click again releases), like pad / touch |
| WeaponsVolume | number | 0–1 | 1 | audio: new bus "Weapons" under InkAudio.Master |
| MovementVolume | number | 0–1 | 1 | audio: new bus "Movement" under InkAudio.Master |
| CrosshairDot | number | 0–10 | 3 | crosshair: every style's dot size × (value / 3) |
| CrosshairWidth | number | 0–10 | 3 | crosshair: every line / ring width × (value / 3) |
| CrosshairLength | number | 0–30 | 8 | crosshair: the cross styles' bar length × (value / 8) |
| CrosshairR / G / B | number | 0–255 | 255 | crosshair: base colour (the hostile / red tints still lerp from it) |
| CrosshairOutline | boolean | – | true | crosshair: navy back layer on / off |
| CrosshairOutlineT | number | 0–1 | 0.2 | crosshair: back layer transparency (today's OutlineTransparency 0.2) |

At the defaults every system must look and behave exactly as today (specs that pin today's numbers keep passing).

## APIs the coordinator's binder will call

### Crosshair (settings-crosshair)
- `CrosshairRig` reads the settings itself in a match (no binder call needed).
- A preview for the info panel: module `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.CrosshairPreview`
  (or next to CrosshairRig; tell the coordinator the path):
  - `CrosshairPreview.new(frame: GuiObject, opts: { Style: string? }?)` — draws the real rig (default style "Rifle")
    centred in `frame`, idle (no bloom / hostile), using the current settings.
  - `:Apply(values: { [string]: any }?)` — redraw with these Crosshair* values (nil = read SettingsController);
    called on every slider change, must be cheap.
  - `:Pop()` — optional small scale pop (×1.25 → 1 over ~0.18 s) on change.
  - `:Destroy()`.

### Key rebinding (settings-rebind)
- Pure module `ReplicatedStorage.Shared.Input.KeyBinds` (or similar; tell the coordinator):
  - `KeyBinds.Actions`: ordered `{ { Id, Label, Group = "COMBAT"|"MOVEMENT"|"EQUIPMENT"|"INTERFACE", Default = { main, spare? }, Hint } }`
    for the 20 rows: COMBAT Shoot (MouseButton1), Aim (MouseButton2), Reload (R), Melee (F), Grenade (G),
    Inspect (V) · MOVEMENT Squid Form (LeftShift / RightShift), Jump (Space), Crouch / Slide (C / LeftControl) ·
    EQUIPMENT Primary (One), Secondary (Two), Utility (Three), Special (Four / Q) · INTERFACE Emote (B),
    Map (M), Score-Board (Tab), Lobby (L), Free Cursor (LeftAlt). Ids should be the InputConfig action names
    where one exists (Fire, Zoom, Reload, Melee, SubWeapon, Inspect, Squid, Jump, Slide, Slot1-3, Special, Emote,
    Map, Leaderboard, Lobby, FreeCursor).
  - `KeyBinds.DisplayName(keyName) -> string` ("LMB", "RMB", "MMB", "SHIFT", "RSHIFT", "SPACE", "LCTRL", "TAB",
    "ALT", "1", "R"...) and `KeyBinds.IsReserved(keyName) -> boolean` (Escape, K, F9, F11, LeftSuper, RightSuper, ...).
- Client controller `Controllers.KeyBindsController` (or similar):
  - `:Get(actionId) -> { string? }` (main, spare key names = Enum.KeyCode / Enum.UserInputType names).
  - `:Set(actionId, slot: 1|2, keyName) -> { Moved: { Action: string, Slot: number }?, Restored: { Action: string, Key: string }?, NoKey: string? }`
    applying PLAN D8: the key moves; the other action loses it; if it then has no key its default comes back when free,
    otherwise `NoKey` names it. Slot 1 can't be emptied.
  - `:Clear(actionId, 2)`, `:Reset(actionId)`, `:ResetAll()`.
  - `.Changed` (Signal or BindableEvent) fired with the action id after any change (also after server sync).
  - `:Capture(onKey: (keyName: string?) -> ()) -> () -> ()` — sinks the next keyboard key or mouse button
    (CAS priority above Menus' 3100, so Q / E / Backspace / Enter / arrows don't reach the menu), calls back with its
    name (nil for Escape = cancel), returns a cancel function. Times out after 5 s with nil.
  - Saves through the new remote (debounced like SettingsController).
- Switch: an `Enabled` attribute (false = today's fixed keys; the panel then shows the keys read-only).

### Zoom / audio
No binder API; they read the settings.

## Coordinator promises
- The new panel ships behind the existing facade; `SettingsDesigner` stays as the V1 rollback.
- The coordinator runs the full suite and every playtest. Sessions run filtered specs only.
