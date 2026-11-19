# Bug 1 — players can't open Settings in a match (2026-11-06, session `bf-settings`)

## Cause

`LobbyController` is switched off on a match server:

```lua
-- LobbyController, line 200
local enabled = RotationConfig.Enabled == true and ReplicatedStorage:GetAttribute(Keys.MatchmakingAttributes.ServerRole) ~= "Match"
```

That gate is intentional (the matchmaking build; `Lobby/Matchmaking.spec` pins it). But LobbyController was the only
code that bound the settings keys:

- K and gamepad Start, through `InputRouting` "Settings" (CAS action `Inkwave.Lobby`, priority 3050);
- the pad's Roblox-menu open (`GuiService.MenuOpened` → `openSettings`).

So on a live match server (a reserved server reached through matchmaking), nothing listened for K or Start, and the
panel could not be opened.

**Evidence: the user's own live session tonight** (`~/Library/Logs/Roblox/0.746.0.7461264_20261107T003919Z_Player_e28c1_last.log`):

- On the lobby server, the 00:39:27 boot logs `[LobbyController] lobby ready (deployed false, profile v4)`.
- On the match server, the 00:40:33 boot (`[LoadingScreen] V2 Match …`) never logs that line: LobbyController
  returned at `Start` (`if not enabled then return end`), before `bindInput()`.

**Why no playtest caught it:** Studio's matchmaking trip keeps the lobby client. LobbyController evaluated `enabled`
when it loaded in the lobby, so K kept working in every Studio match, including the 11-02 FPS-pill duel.

What already worked on a match server, because none of it goes through LobbyController:

- `UIController:OpenMenu("Settings")` itself. Menus runs settings-only there too: its flag is `RotationConfig.Enabled` only.
- The Final HUD's `KeyBar.SettingsBtn` click: Trythis → `MatchHud` Act "Settings" → `UIController:OpenMenu`.
- The touch SETTINGS button while alive (MobileController).

One more gap on a match server: with the panel open, nothing set the input context to Menu. On a lobby server,
LobbyController's `apply` does that. Without it, gameplay input (fire, move, pad look) and the touch controls stayed
live under the panel.

## Fix

### 1. `UIController.Menus` (owned by bf-settings)

This is the settings-only facade.

**New binding, `InkMenu.SettingsKey`:**

- Keys: K and ButtonStart, the same as `InputRouting.Keys.Settings`.
- Priority 3040: below the lobby's 3050, above InputController's 3000.
- Bound at `Mount` in settings-only mode.

**Every press first checks `ContextActionService:GetBoundActionInfo("Inkwave.Lobby")`:**

- **Lobby binding present** (a lobby server, Studio's trip): Pass and do nothing. The lobby decides, so the lobby
  server's behaviour is unchanged.
- **Lobby binding absent** (a match server), the lobby's own rules apply:
  - K toggles the panel (Sink);
  - Start only opens it and passes on, because the Roblox menu may open with it;
  - typing passes;
  - on a pad, `GuiService.MenuOpened` opens the panel underneath the Roblox menu.

**Input context (`holdSettingsContext`, called from `applySettingsOnly`):**

- Only when the lobby binding is absent, and only if the context is Gameplay.
- Opening the panel sets the context to Menu. Gameplay input stops, the touch controls hide, and the cursor is free
  (UiScreens already frees it for the Settings layer).
- Closing puts Gameplay back, unless something else changed the context meanwhile.
- Map, Menu and Disabled are never taken.
- `Destroy` gives a held context back.

**Inspect** gains `SettingsKeys`, `LobbyKeys` and `HeldContext`. **DevBridge** gains `"SettingsKey"`
(`"K"` / `"Start"` → the result name).

**Internal hooks for the spec:** `MenuSystem._settingsKeyPress`, `_holdSettingsContext`, `_lobbyKeysBound`,
`SettingsKeyAction`, `SettingsKeyPriority`, `LobbyKeysAction`.

**Header doc** updated.

### 2. Touch: SETTINGS while splatted (`MobileController`, `MobileController.TouchView`)

Before, the Chat 39 touch SETTINGS button showed with the full controls only. While splatted (MapOnly) it was hidden
and its tap refused, so touch had no way to Settings while splatted.

The death screen (SplattedScreen) is transparent and not Active around the MAP / SETTINGS corner, so the button now
shows in MapOnly too, and the tap opens there.

- **Switch:** `TouchView.SettingsWhenSplatted = true` (module field). Set it to `false` for the old rule.
- `MobileController.openSettings` follows the same switch.
- Header doc updated.

### Not changed

- LobbyController, KeyBinds, InputConfig, SettingsLayout and MatchHud: no edits to the shared / hot files, so no
  message to bf-fp-only was needed.
- CameraController and anything first-person: those belong to bf-fp-only.

## Checksums ((h*31+byte) mod 2^32)

| Script | Before (bytes / sum) | After (bytes / sum) |
|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus` | 65767 / 2688741807 | 71984 / 1688783434 |
| `…Controllers.MobileController` | 44358 / 3178204466 | 44670 / 538673065 |
| `…Controllers.MobileController.TouchView` | 21501 / 3137728549 | 21932 / 1660163560 |
| `ServerStorage.Tests.Menus.SettingsInMatch.spec` (new) | — | 11099 / 4283452901 |

- Copies: `before/*.lua`, `after/*.lua`.
- Exact edit strings: `tools/menus_edits.json`, `tools/touchview_edits.json`, `tools/mobilecontroller_edits.json`.
- Builders: `tools/menus_edits.py`, `tools/touch_edits.py`.
- Checksum tool: `tools/checksum.py`.
- The three script pushes were checked in Studio against the local after-copies (byte count + checksum), and each module requires / compiles cleanly.

**Rollback:** push `before/<Script>.lua` back, after checking that Studio's current checksum equals the "After" column.
For touch alone, set `TouchView.SettingsWhenSplatted = false` instead.

## Specs

`Tests/Menus/SettingsInMatch.spec` (new):

- Match server: K toggles, Start opens and passes, and a destroyed facade passes.
- Lobby binding present: everything passes.
- Old full menus: pass.
- Context: Gameplay → Menu → Gameplay; changed meanwhile → left alone; Map / Menu / Disabled untouched; Destroy restores.
- Lobby binding present: the context is untouched.
- Wiring: the lobby's action name and priority are read from LobbyController's source; the binding sits above
  InputConfig.ActionPriority; InputRouting keys; the bind at Mount; the call in applySettingsOnly.
- Touch: TouchView rendered in Edit mode, full vs splatted, with the switch both ways; MobileController's gate.

### Spec runs (Edit mode, filtered, 01:16–01:20 UTC 11-07)

| Filter | Passed | Failed | Skipped | Notes |
|---|---|---|---|---|
| `SettingsInMatch` (new) | 8 | 0 | 0 | |
| `Menus` | 270 | 0 | 2 | baseline on 11-02 was 261 / 0 |
| `CrossPlatform` (touch layout / mobile) | 92 | 0 | 1 | |
| `Lobby/Matchmaking` (reads Menus' source) | 32 | 0 | 0 | |
| `PreviewInput` (InputRouting keys) | 12 | 0 | 0 | |
| `KeyBindsRuntime` | 9 | 1 | 0 | see below |

The KeyBindsRuntime failure is **not from this change**:

- It is `KeyBindsRuntime.spec:225`, "HudKeycaps press their caps with the keys in force (mouse buttons too) and
  refresh on Changed": `nil ~= {1="Reload"}`.
- `final-settings-build` recorded it as failing alone on 11-02.
- KeyBinds and HudKeycaps are untouched here.

Re-verified after every run: all four scripts still match the "After" checksums in Studio.

**Note: the Studio MCP link dropped at 01:13 UTC** (Studio log: `LuaHangedScript … ModelContextProtocol.WebSocket`,
then `Failed ws recv` on `localhost:13469/studio`), mid-push of the spec. It came back on its own at ~01:16. The spec
had landed intact before the drop: checksum verified.

## Live checks owed (lead, in a playtest)

In Studio, the trip keeps LobbyController bound, so K works through the lobby, as before. To exercise the match-server
path, unbind the lobby's action on the client: a real match server never binds it.

1. Join: `MatchmakingController.DevBridge:Invoke("Join", "Duels1v1")`, which deploys in about 5 s.
2. Lobby path unchanged:
   - Press K: Settings opens. Press K again: it closes.
   - `PlayerGui.InkMenu.DevBridge:Invoke("Inspect")` should show `SettingsKeys = true`, `LobbyKeys = true`,
     `HeldContext = nil`.
3. Simulate a live match server, on the Client datamodel:
   `game:GetService("ContextActionService"):UnbindAction("Inkwave.Lobby")`. Then `Inspect().LobbyKeys` should be false.
4. **PC, alive:**
   - Press K: the FinalSettings panel opens. `Inspect()` should show `Screen = "Settings"`, `InputContext = "Menu"`,
     `HeldContext = "Gameplay"`. The mouse is free (`UserInputService.MouseBehavior` = Default). Clicks don't fire the gun.
   - Press K again: it closes. The context is Gameplay, and first person re-locks the mouse (LockCenter).
   - BACK / Backspace also close it.
5. **PC, splatted** (sea-death recipe): K opens over the death screen, and K closes it.
6. **HUD button:** hold Left Alt (frees the cursor in first person) and click
   `GameplayHUDScreen.Screen.KeyBar.SettingsBtn`. It opens. (This path never used LobbyController.)
7. **Gamepad:** `PlayerGui.InkMenu.DevBridge:Invoke("SettingsKey", "Start")` returns "Pass", and the panel opens.
   B closes it. A real pad's Start opens it under the Roblox menu.
8. **Touch:** `MobileController.DevBridge:Invoke("ForceTouch", true)`.
   - Alive: `Invoke("Settings")` returns true. While the panel is open the touch controls hide
     (`Invoke("Inspect").Mode` = "Hidden").
   - Close it, then get splatted: `Invoke("Inspect").Settings.Visible` should be true, and `Invoke("Settings")` returns
     true (it opens).
   - Look at the SETTINGS gear under MAP on the death screen at 844×390 and 1464×640.
9. End the playtest afterwards. The lobby's K binding stays unbound for the rest of that session.

**Live servers:** the fix reaches them only after a publish. The real proof is a live match joined from the lobby:
press K there.
