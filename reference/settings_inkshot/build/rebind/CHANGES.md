# Key rebinding (settings-rebind session, 2026-10-15)

Part of the InkShot Settings build (`../../PLAN.md` §5.4 and D7–D9, `../CONTRACT.md` "Key rebinding"). It covers
keyboard and mouse rebinding for the CONTROLS tab: storage, the remote, rebinding at runtime, key captions that refresh,
and the capture API. Everything is in the WIP place (Edit mode): exact-string `multi_edit` hunks on existing scripts,
whole-source pushes only for scripts this session created, and checksum checks before and after every push.
No playtests were run.

## What the panel calls (API)

**`ReplicatedStorage.Shared.Input.KeyBinds`** (new, shared). This module holds the rules and the live store:
- `KeyBinds.Actions`: **18** ordered rows (the contract said 20, but its own list has 18).
  - Each row is `{ Id, Label, Group, Default = { main, spare? }, Hint, Source = "Input" | "Hud" }`.
  - COMBAT: Fire "Shoot" (LMB), Zoom "Aim" (RMB), Reload (R), Melee (F), SubWeapon "Grenade" (G), Inspect (V).
  - MOVEMENT: Squid "Squid Form" (LeftShift / RightShift), Jump (Space), Slide "Crouch / Slide" (C / LeftControl).
  - EQUIPMENT: Slot1 "Primary" (One), Slot2 "Secondary" (Two), Slot3 "Utility" (Three), Special (Four / Q).
  - INTERFACE: Emote (B), Map (M), Leaderboard "Score-Board" (Tab), Lobby (L), FreeCursor "Free Cursor" (LeftAlt).
  - Defaults come from InputConfig, so the `GameplayNewInput = false` rollback changes them too. The Hud rows are
    the keys that MatchHud and InputController read themselves.
- Key names and display:
  - `KeyBinds.DisplayName(name)` returns the key cap: "LMB", "RMB", "MMB", "SHIFT", "RSHIFT", "SPACE", "LCTRL",
    "TAB", "ALT", "1", "R", "NUM1", and so on.
  - `KeyBinds.IsReserved(name)` and `ReservedReason(name)` cover: Escape, K, F9–F12, the Win/⌘ keys, Menu, Print,
    "/" (chat), "\" and "]" (admin), WASD and the arrows.
  - `IsKeyName`, `InputOf`, `NameOf(input)`.
- Pure rules: `KeyBinds.Set / Clear / Reset(overrides, …) -> (newOverrides, Result)` apply the D8 rule.
  `Resolve`, `Compact`, `sanitize`, `validateBinds` and `validateRequest` handle storage.
- Live state (client): `SetOverrides`, `Overrides`, `Get`, `All`, `Rebound`, `Matches`, `IsHeld`, `InputOverrides`,
  `GlyphInputs`, and `Changed: Signal<{ ids }>`.
- Constants: `KeyBinds.CaptureSeconds = 5`, `MaxKeys = 2`, `MaxActions = 24`.
- Rollback switch: the **`Enabled`** attribute (true) on this module.

**`StarterPlayer.StarterPlayerScripts.Client.Controllers.KeyBindsController`** (new) is the contract's controller:
- `.Actions` and `.Changed` (a Signal that fires once per action id that changed, including after a server sync and
  after an Enabled flip).
- `:Get(id)`, `:GetAll()`, `:Default(id)`.
- `:Set(id, slot, keyName)` returns `{ Changed, Moved = { Action, Slot }?, Restored = { Action, Key }?, NoKey = id?, Error? }`.
  `Error` is one of "ReadOnly", "UnknownAction", "BadSlot", "BadKey", "Reserved", "MainRequired".
- `:Clear(id, 2)`, `:Reset(id)`, `:ResetAll()`.
- `:IsEnabled()`, `:IsReadOnly()`.
- `:DisplayName`, `:IsReserved`, `:ReservedReason` pass through to KeyBinds.
- `:Capture(onKey) -> cancel`:
  - It binds ContextActionService `Inkwave.KeyCapture` at **3200**, above Menus and the Equip frame (3100).
  - It listens to `Enum.UserInputType.Keyboard` and mouse buttons 1–3. UserInputService also sees mouse buttons
    pressed over the panel.
  - `onKey(name)` receives reserved keys too, so the panel can show RESERVED. Backspace comes back as "Backspace",
    which the panel uses as "clear the spare".
  - `onKey(nil)` means Escape, the Roblox menu opened, or the 5 s ran out.
  - `cancel()` is silent. A new Capture cancels the old one. Pad buttons are ignored. In read-only mode it calls
    `onKey(nil)` at once.
- `:IsCapturing()` stays true until the captured mouse button is released. The panel should ignore its own button
  clicks while it is true.
- Saving works like SettingsController: `RequestSaveKeyBinds { Version = 1, Binds = KeyBinds.Overrides() }` is sent 1 s
  after the last change, once the profile has arrived. A PlayerDataSync applies `view.KeyBinds` unless local edits are
  still unsent.
- Studio-only `DevBridge` (BindableFunction under the controller) takes these commands:
  - "State";
  - "Set" { Id, Slot, Key };
  - "Clear" { Id, Slot? };
  - "Reset" Id;
  - "ResetAll";
  - "Save" (flush now);
  - "Capture" (the result lands in the bridge's attribute `CaptureResult`).

**The clash rule (D8 ★A), as built.** A key belongs to one action.
- Setting a key that another action holds moves it there. If it was that action's main key, its spare moves up.
- If that action is left with no key, its default keys come back where they are free (`Restored`). Otherwise it has
  none (`NoKey`).
- The key previously in the target slot is let go.
- A key already in the other slot of the same action swaps slots. A lone main key stays the main.
- Slot 2 on an action with no keys sets its main.
- A main key can't be cleared (`MainRequired`).
- Example: Reload set to T, then T set on Melee, gives "T moved from Reload · Reload is back on R".

## What changed (paths, checksums `(h*31+byte) mod 2^32`)

| Script | Before (bytes / sum) | After (bytes / sum) | Change |
|---|---|---|---|
| `ReplicatedStorage.Shared.Input.KeyBinds` | new | 28731 / 222017565 | Rows, rules, validators, live store, `Enabled` attribute (true). |
| `Client.Controllers.KeyBindsController` | new | 14287 / 3892378412 | The contract API, saving, capture, DevBridge. |
| `Shared.Config.InputConfig` | 16860 / 1919832345 | 17246 / 516969458 | Slide `Keys = { C, LeftControl }` (PLAN C8: LCTRL is the spare) + header note. |
| `Shared.Input.Glyphs` | 19158 / 2436281068 | 19920 / 142758916 | `keyboardList` lists a rebound action's keys in force (`KeyBinds.GlyphInputs`), main first. |
| `Shared.Networking.Remotes` | 13531 / 2677116753 | 13877 / 704329971 | + `RequestSaveKeyBinds = c2s("SaveKeyBindsRequest", "DataService", 3, 1, …)`. |
| `Shared.Config.SecurityConfig` | 17359 / 3298492375 | 17435 / 3847583416 | + "RequestSaveKeyBinds" in `Actions.Ignore.Allowed` (like RequestSaveSettings). |
| `Shared.Types.Net` | 19566 / 3193323015 | 19893 / 2632173480 | + `export type SaveKeyBindsRequest`. |
| `DataService` | 15012 / 1354557420 | 16313 / 1148923537 | Validator `KeyBinds.validateRequest` + handler `onSaveKeyBinds`: it stores `KeyBinds.sanitize(payload.Binds)` and skips when nothing changed. |
| `DataService.ProfileSchema` | 64858 / 1362823203 | 66464 / 298384617 | Schema **v12** field `KeyBinds`: `new` {}, reconcile `KeyBinds.sanitize`, validate `KeyBinds.validateBinds`, view copy (untyped alias, see the Types.Player hunk below). |
| `DataService.Migrations` | 24005 / 532564832 | 25130 / 4188261818 | `CurrentVersion = 12`; `v11ToV12` adds `KeyBinds = {}` (keeps a stored table). |
| `Client.Controllers.InputController` | 26984 / 2740202684 (after the zoom session's edit) | 29328 / 1318595711 | `applyKeyBinds` on Init and `KeyBinds.Changed`: release held inputs, `InputBindings.Rebuild(KeyBinds.InputOverrides())`, unbind / rebind every `Inkwave.<Action>` (maid cleanup once per name). Left Alt reader uses `KeyBinds.Matches("FreeCursor", input)`. |
| `InputController.InputBindings` | 12407 / 2489922922 | 17142 / 1523968534 | Maps built by `build(overrides)`: once at load (strict: a clash errors) and by `Rebuild(overrides)` (soft: clashing or movement inputs are left out and returned). A Super Jump digit on a non-slot action is gated "Slot" (like 4 for the Special). Also `KeysFor(action)`. |
| `UIController.MatchHud` | 118498 / 4047446267 | 119216 / 4294099285 | L reader uses `KeyBinds.Matches("Lobby")`; Tab via `KeyBinds.IsHeld("Leaderboard")`; on `KeyBinds.Changed` it resets `_keysDevice` and GameplayScreen's `_device`, so the once-per-device caps are written again. |
| `MatchHud.KeyHints` | 2707 / 557265278 | 4225 / 2870121665 | Scoreboard / Board / Lobby read KeyBinds once rebound ("" with no key). Bound actions follow Glyphs. |
| `MatchHud.HudKeycaps` | 18145 / 2729336202 | 21186 / 3092245589 | `inputsFor` (keys in force + mouse + pad), `keysFor` built on it, `_fillKeys`, `:RebindKeys()` on `KeyBinds.Changed`; mouse buttons press caps too. |

Specs:

| Spec | Before | After | Change |
|---|---|---|---|
| `Tests.InputCamera.KeyBinds.spec` | new | 16762 / 1157083901 | Rows/defaults, key names, reserved, D8 cases, stored form, validators, live store, Enabled. |
| `Tests.InputCamera.KeyBindsRuntime.spec` | new | 11718 / 1017624024 | Rebuild = shipped maps on nil; rebound keys and mouse in InputBindings + InputProcessor; Super Jump gate; soft clash; CAS inputs; Glyphs / KeyHints / HudKeycaps refresh; Enabled = false. |
| `Tests.Data.KeyBindsStorage.spec` | new | 6016 / 3444134044 | Remote definition + allow-list, Net validator drops bad payloads as "Schema", ProfileManager Update / view copy. |
| `Tests.Data.Fixtures.ProfileV12` | new | 754 / 2210130225 | Golden v12 profile: Reload T, Squid without spare, Score-Board CapsLock, Lobby no key. |
| `Tests.Data.Migrations.spec` | 62153 / 3610527067 | 67408 / 4267122121 | v12 everywhere (as the v11 bump did) + a "v11 -> v12" block (6 tests). |
| `Tests.Data.ProfileSchema.spec` | 24353 / 755554979 | 24439 / 1332224950 | v12, KeyBinds {} on new profiles. |
| `Tests.Data.RecentMatches.spec` | 11077 / 3730111961 | 11111 / 793196924 | The chain ends at v12. |
| `Tests.QA.Integration.RemoteFuzz.spec` | 23713 / 25913599 | 24148 / 4157290905 | + `RequestSaveKeyBinds` template, with two independent invalid fields (Version "not-a-number", key "QaNoSuchKey"). |

Copies: `before/`, `after/` (the after copies were pulled back from live and match), `new/` (sources as pushed),
`hunks/` (exact JSON hunks, verified to rebuild `after/` from `before/`), `specs/` (spec before/after +
`patch_data_specs.py`). `server.py` is the local bridge (port 8931).

## Behaviour with nothing rebound

- `KeyBinds.Defaults()` is the same as `Today()`, which equals InputConfig, plus Tab / L / Left Alt for the Hud rows.
- With nothing rebound, `InputOverrides()` and `GlyphInputs()` return nil, so:
  - InputController never calls Rebuild;
  - Glyphs, KeyHints and HudKeycaps take their old code paths;
  - the Tab, L and Left Alt readers match the same keys as before.
- The one deliberate change to the shipped keys is **Left Ctrl now slides** (InputConfig, plan C8 "Crouch / Slide
  C / LCTRL"). I first put it only in KeyBinds. CrossPlatform/Glyphs ("names only inputs bound in InputConfig") then
  failed, and every player would have run a rebuild at boot. So it went into InputConfig, where the shipped keys live.
  LeftControl was unbound before (MAP §D3).
- **Gamepad and touch are unchanged.** Pad buttons, triggers, touch glyphs and MobileController are not touched.

## Rollback

- **Runtime switch:**
  `game.ReplicatedStorage.Shared.Input.KeyBinds:SetAttribute("Enabled", false)`.
  - Clients follow the attribute at once (KeyBinds.Refresh): the shipped keys everywhere, InputBindings rebuilt to the
    shipped maps, and every key cap back.
  - KeyBindsController turns read-only (`Error = "ReadOnly"`, Capture returns nil) and sends nothing.
  - Profiles keep their KeyBinds, which is harmless.
- **LCTRL:** revert the InputConfig Slide hunk (`Keys = { Enum.KeyCode.C }`).
- **Code:** `before/` holds every script as it was.
  - **Do not revert Migrations / ProfileSchema once profiles have been saved at v12.** A v11 server would load them
    read-only as FutureVersion.
  - The client side (InputController, InputBindings, Glyphs, KeyHints, HudKeycaps, MatchHud) can be reverted alone.

## Specs run (Edit mode, filtered, Studio drawing)

| Filter | Result |
|---|---|
| `Data/` (includes the 3 updated specs, the fixture, `Data/KeyBindsStorage`) | 329 passed, 0 failed, 2 skipped before KeyBindsStorage existed; `Data/KeyBindsStorage` 5 / 0 |
| `InputCamera/` (all; includes InputProcessor, AimSettings, ZoomInput, Settings) | 154 / 0 / 0 (before the new specs) |
| `InputCamera/KeyBinds` (KeyBinds.spec + KeyBindsRuntime.spec) | 31 / 0 / 0 |
| `CrossPlatform/` (Coverage 13, Glyphs 11, TouchParity 6, …) | 91 / 0 / 0, after moving LCTRL into InputConfig (Glyphs failed 10/1 before that) |
| `Hud/HudText` 8/0 · `Hud/HudCues` 18/0 · `Hud/Leaderboard` 12/0 · `Hud/LobbyLeave` 4/0 · `Hud/GameplayNew` 6/0 · `Hud/SplattedScreen` 33/0 · `Hud/HudScreens` 39/0 · `Menus/HudFollowUps` 1/0 | all pass |
| `Weapons/InspectGate` 22/0 · `Lobby/PreviewInput` 12/0 · `Damage/NoClientDamage` 3/0 | pass |
| `Core/Contracts` 10/0 · `UIKit/Contracts` 9/0 · `Security/SuspicionModel` 33/0 · `Foundation/Net` 34/0 | pass |
| `QA/Integration/RemoteFuzz` | 0 / 0 / 1 skipped (it needs a running playtest; the template is in) |

Final combined pass after every push (same Studio, end of the session):
- InputCamera/ 185 / 0 / 0
- CrossPlatform/ 91 / 0 / 0
- Data/ 334 / 0 / 2
- Hud/HudText 8 / 0, Hud/HudCues 18 / 0, Hud/Leaderboard 12 / 0
- Weapons/InspectGate 22 / 0, Lobby/PreviewInput 12 / 0, Damage/NoClientDamage 3 / 0
- Core/Contracts 10 / 0, UIKit/Contracts 9 / 0

Extra Edit-mode checks (not specs):
- The real `InputController:Init()` bound `Inkwave.Reload` = R, ButtonX @3000.
- After `KeyBinds.SetOverrides({ Reload = {"T"}, Fire = {"Y"}, SubWeapon = {"MouseButton1"} })`, CAS showed
  Reload = T, ButtonX; Fire = Y; SubWeapon = MouseButton1, ButtonB.
- `SetOverrides(nil)` put everything back.
- All 28 `Inkwave.*` bindings were unbound afterwards, and `GuiService.AutoSelectGuiEnabled` was restored.
- KeyBindsController smoke test: D8 through the controller, Clear / Reset / ResetAll, Capture bound at 3200 and
  unbound on cancel, read-only mode.

## For the coordinator

- **Types.Player hunk (your file):** add to `ProfileView`:
  `KeyBinds: { [string]: { string } }?, -- (2026-10-15, schema v12) rebound keys: Shared/Input/KeyBinds rows that differ from the defaults`.
  ProfileSchema uses an untyped alias until then, as it does for WeaponKills.
- **The lobby's InputRouting keys:** F Deploy, Backspace / B Back, Q / E tabs, R Skin and K Settings are not rebindable
  rows (D9), so their texts never change. Nothing was needed there.
- **The Equip frame's 1–4 keys** (EquipController CAS 3100) stay fixed. If Slot1–3 are rebound, the Equip frame still
  picks with 1–4.

## Known limits

- **Prompts read through `Catalog.key`** (SplattedScreen, Menus). If an action has **no key** (NO KEY state), Glyphs
  returns "" and Catalog falls back to its static table (Squid "SHIFT", Special "F", Map "TAB"…). This only happens
  while a row has no key; Catalog is UIController's.
- **Rebound mouse buttons for Lobby / Free Cursor** are ignored when a GUI processed the click. This is the same rule
  the keys follow.
- **The capture's Escape:** Roblox may consume Escape for its own menu. `GuiService.MenuOpened` ends the capture with
  nil in that case.

## Live checks owed (only a playtest can prove these)

1. **Join migrates to v12.** The Studio test profile migrates on join. `KeyBindsController.DevBridge "State"` should show
   `HasProfile = true`, `Overrides = {}`.
2. **Capture in the real panel:**
   - Q / E / Backspace / Enter / arrows are captured and don't switch tabs or close the panel;
   - Escape cancels;
   - LMB / RMB / MMB over the panel are captured, and the captured click doesn't press a panel button
     (`IsCapturing`);
   - it times out after 5 s.
3. **A rebound key in a match:**
   - Reload on T: T reloads and R does nothing;
   - the GameplayNew key bar shows T, and its keycap sinks on T;
   - the same for Tab moved elsewhere (hold to open the board), L (Lobby row) and Left Alt (free cursor).
4. **A digit on a non-slot action** (e.g. Reload on 5) works in a match, and pin 5 still works with the map held.
5. **Saving:**
   - `RequestSaveKeyBinds` arrives about 1 s after the last change;
   - a rejoin keeps the binds;
   - `QA/Integration/RemoteFuzz` in a playtest stays green with the new template.
6. **Enabled = false mid-session** puts the shipped keys back at once, and the panel turns read-only.
7. **Left Ctrl slides by default.**
8. **V1 HUD layout only:** GameplayScreen's once-per-device key caps update after a rebind (MatchHud resets
   `_device`).
