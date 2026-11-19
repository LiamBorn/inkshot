# 6. Input bindings — code map (fp-code-map session, 2026-10-20)

Read-only map of today's input code for the first-person + fast-movement rework. All paths are under `reference/`.
"(inferred)" = my reading, not stated in code. Line numbers refer to the copy named in the table.

## 0. Copies used

| Script (place path) | Copy used | Date | Why |
|---|---|---|---|
| `ReplicatedStorage.Shared.Config.InputConfig` | `lobby_camera/code/mirror/ReplicatedStorage.Shared.Config.InputConfig.lua` | 10-18 12:33 | md5 `47f031…` is the same as `teleport_inkshot/build/camera-input/after/InputConfig.lua` and `gameplay_hud_new/build/input/after/InputConfig.lua` (10-16, 19449 B). It has had no edits since 10-16. |
| `StarterPlayer…Controllers.InputController` | `lobby_camera/code/new/…InputController.lua` | 10-18 13:21 | Pushed by the lobby-camera session (CHANGES.md "code/new = pushed"), 35736 B. The `mirror/` copy, 33344 B, is the 10-16 version without SetMenuLook / AddMouseLook. |
| `…InputController.InputProcessor` | `lobby_camera/code/new/…InputProcessor.lua` | 10-18 13:21 | Pushed (35669 B). `mirror/` is 34324 B, from before the push. |
| `…InputController.InputBindings` | `lobby_camera/code/mirror/…InputBindings.lua` | 10-18 | md5 = `teleport_inkshot/build/camera-input/after/InputBindings.lua` (10-16) |
| `…InputController.InputMath` | `lobby_camera/code/mirror/…InputMath.lua` | 10-18 | 3259 B, unchanged since 10-07 |
| `…InputController.FlagCarry` | `lobby_camera/code/mirror/…FlagCarry.lua` | 10-18 | 10937 B, the same as `gameplay_hud_new/build/input/new` |
| `ReplicatedStorage.Shared.Input.KeyBinds` | `teleport_inkshot/build/camera-input/after/KeyBinds.lua` | 10-16 16:51 | Newest (29150 B). It adds the Map hint to the gameplay_hud_new copy (29008 B). |
| `…Controllers.KeyBindsController` | `gameplay_hud_new/build/input/pull/Client.KeyBindsController.lua` | 10-16 | md5 = settings_inkshot/build/rebind/after (10-15) |
| `…Controllers.MobileController` | `lobby_camera/code/mirror/…MobileController.lua` | 10-18 | md5 = `gameplay_new_live/input/after/MobileController.lua` (10-14) |
| `ReplicatedStorage.Shared.Config.TouchConfig` | `gameplay_hud_new/build/input/pull/…TouchConfig.lua` | 10-16 | md5 = gameplay_new_live/input/after (10-14) |
| `ReplicatedStorage.Shared.Config.SettingsConfig` | `lobby_camera/code/mirror/…SettingsConfig.lua` | 10-18 | 4321 B, with the InkShot fields |
| `…WeaponController.AimSettings` | `settings_inkshot/build/zoom/after/…AimSettings.lua` | 10-15 | only copy |
| `…Controllers.CameraController` | `lobby_camera/code/new/…CameraController.lua` | 10-18 | pushed |
| `ReplicatedStorage.Shared.Config.CameraConfig` | `lobby_camera/code/new/…CameraConfig.lua` | 10-18 | pushed |
| `…Controllers.MovementController` | `lobby_camera/code/mirror/…MovementController.lua` | 10-18 | 48289 B, = gameplay_new_live/slide/after |
| `ReplicatedStorage.Shared.Movement.SquidForm` / `Config.PlayerConfig` / `Config.FlyConfig` | `weapons_redesign/code/mirror/` (PlayerConfig also `teleport_inkshot/build/camera-input/before/PlayerConfig.lua` 10-16, same size) | 10-13 / 10-16 | no later copies |
| `…LobbyController.InputRouting` | `lobby_hud_new/build/code/InputRouting.lua` | 10-19 21:22 | pushed with LobbyHUDNew (CHANGES "LIVE"). It only adds Gamemodes / Pass to Back. |
| `…Controllers.EquipController` | `lobby_hud_new/build/before/EquipController.lua` | 10-19 | Pulled live on 10-19. md5 size 49217 = loadout_select/build/flow/after. |
| `…Controllers.EmoteController` | `gameplay_hud_new/build/input/pull/Client.EmoteController.lua` | 10-16 | = gameplay_new_live/emote/after |
| `…LobbyController.Showroom.Input` | `lobby_camera/code/mirror/…Showroom.Input.lua` | 10-18 | |
| `…UIController.Menus` | `settings_inkshot/build/rebind/pull/…UIController.Menus.lua` | 10-15 | newest |
| `…UIController.MatchHud` | `gameplay_hud_trythis/build/feed/code/MatchHud.lua` | 10-19 | pushed (Trythis build) |
| `MatchHud.Screens.GameplayHUDNew` | `gameplay_hud_trythis/build/weapons/code/GameplayHUDNew.lua` | 10-19 | pushed (WeaponSlots cards) |
| `MatchHud.Screens.GameplayHUDNew.Trythis` | `gameplay_hud_trythis/build/fixes2/code/Trythis.lua` | 10-19 22:43 | pushed (fixes2 CHANGES "all live") |
| `MatchHud.HudKeycaps` | `gameplay_hud_trythis/build/lead/code/HudKeycaps.lua` | 10-19 | |
| `MatchHud.KeyHints` | `deathscreen_inkshot/build/before/KeyHints.lua` | 10-17 | pulled live (5197 B, = gameplay_hud_new after) |
| `ReplicatedStorage.Shared.Input.Glyphs` | `gameplay_hud_new/build/input/pull/…Glyphs.lua` | 10-16 | = settings_inkshot rebind after |
| `Menus.Model.InkShotLayout` | `teleport_inkshot/build/camera-input/after/InkShotLayout.lua` | 10-16 | newest |
| `MapController` | `gameplay_hud_trythis/build/minimap/code/MapController.lua` | 10-19 | |
| `AdminController` / `AdminDashboardController` / `AdminDashboardConfig` | `admin_dashboard/build/after/review_fixes/` | 10-14 | newest |

Coordinator note followed: I also searched short names (`InputRouting.lua`, `EquipController.lua`, `Trythis.lua`, …). For every script I took the newest copy that was after/new/pushed.

---

## 1. Architecture in one paragraph

**InputConfig** (a frozen table, read once at module load) declares the actions, keys, pad buttons, triggers and context rules.
- **InputBindings** builds lookup maps from it. The check at load is strict: two actions that share an input in a context where both are on throw an `error` (line 142), and InputController then fails to load.
- **InputProcessor** is the pure state machine: sources, Hold/Press, toggles, latches, long presses, look integration.
- **InputController** wires Roblox to it:
  - it binds every action through ContextActionService at priority **3000**;
  - it sinks an input only while its action is enabled;
  - it reads the sticks and triggers from UserInputService;
  - it locks the mouse every render step;
  - it fires Signals that the controllers subscribe to.
- **KeyBinds** (shared) and **KeyBindsController** (client) layer the player's keyboard/mouse rebinds over InputConfig through `InputBindings.Rebuild`. Pads and touch are never rebound.
- **MobileController** draws the touch controls and feeds `SetVirtualAction` / `SetVirtualMove` / `AddVirtualLook`.
- Some keys are read outside InputConfig with raw UserInputService: Tab, L, Left Alt, Z, K (CAS), `\`, `]`, F6, and the admin fly keys. They stay outside on purpose: CrossPlatform/Coverage forbids keyboard-only InputConfig actions.

**ContextActionService priority stack** (higher wins; a binding sinks its key only when its rule allows):

| Priority | Binder | Keys |
|---|---|---|
| 3200 | KeyBindsController capture (`Inkwave.KeyCapture`, only while capturing) | every key, MB1-3 |
| 3120 | EmoteController wheel (while open; EmoteConfig.Priority) | 1-6, pad A, pad B, Backspace |
| 3100 | UIController.Menus (settings panel etc.) | Backspace / B, Q / E / LB / RB, Return, C / X (queue cancel), P (not bound in settings-only mode) |
| 3100 | EquipController (LoadoutSelect, while open) | 1-9, 0, Q, E, LB, RB, pad X, Backspace, B |
| 3090 | Showroom.Input (lobby weapon room, while open) | RT, R / X, F / Y, V / DPadUp, Q / E, LB / RB, Esc / Backspace / B |
| 3060 | LobbyController bundle card | Esc, Backspace, B |
| 3050 | LobbyController.InputRouting (lobby **and** match) | F / pad X Deploy, Backspace / B Back, Q / LB, E / RB tabs, R / Y Skin, K / Start Settings |
| 3000 | InputController `Inkwave.<Action>`, `Inkwave.Move`, `Inkwave.Triggers` | all InputConfig inputs |
| 2000 | Roblox default control scripts | |

(src: lobby_hud_new/build/code/LobbyController.lua:137,148; gameplay_new_live/emote/after/…EmoteConfig.lua:121; lobby_hud_new/build/before/EquipController.lua:470; …Showroom.Input.lua:32; Menus.lua:99; KeyBindsController.lua:66)

---

## 2. Complete binding table

Contexts (InputConfig CONTEXTS, lines 372-446):
- **Gameplay**: deployed in a match, mouse locked.
- **Map**: the held or latched map, or SetContext("Map"). Move, Squid, Jump, Special, Map, SuperJump and Reload are on. Look, Fire, Sub, Slot, Zoom, Inspect, Emote, Slide and Melee are off.
- **Menu**: the lobby and every menu. Every gameplay action is off. Look is on only while `SetMenuLook` is set (lobby plate).
- **Disabled**: also used while the match phase locks controls (Loading / Intro / Ended / Results / Resetting).

"Rebind?" = has a row in the InkShot Settings CONTROLS tab (KeyBinds, keyboard/mouse only).

### 2a. InputConfig actions (InputController, CAS 3000)

| Action | Keyboard / mouse | Gamepad | Touch | Context | Defined in | Rebind? |
|---|---|---|---|---|---|---|
| Move | W A S D + arrow keys (normalised ≤ 1) | left stick (radial DZ 0.14 / outer 0.95) | dynamic stick, left half (SplitX 0.5, radius 110 u, DZ 0.12 / 0.9, follows the finger) | Gameplay, Map | InputConfig MOVE_KEYS :356; InputProcessor.recomputeMove :232 | **no** (KeyBinds reserves WASD and arrows) |
| Look | locked mouse delta, 0.120321°/px × MouseSensitivity | right stick (see §4) | right-half drag, plus drags that start on FIRE / SQUID / BOMB (DragLook) | Gameplay; Menu only with SetMenuLook (lobby) | InputProcessor.AddMouseDelta :743, Update :789, AddVirtualLook :775 | no |
| Fire | LMB (Hold) | RT (trigger > 0.3) | FIRE 180 u (hold, drag aims) | Gameplay (off while Left Alt frees the cursor: SetSuppressed) | InputConfig :104 | yes "Shoot" |
| **Squid** (squid form / swim) | **LeftShift + RightShift** (Hold; the ToggleSquid setting turns it into a toggle) | **LT** (trigger > 0.3) | SQUID 130 u (hold, drag steers) | Gameplay, **Map** | InputConfig :113; InputProcessor isToggle :155 | yes "Squid Form" |
| Jump | Space (Press) | A | JUMP 130 u | Gameplay, Map | :121 | yes |
| SubWeapon (quick grenade) | G (Hold: aim, release: throw) | B | BOMB 116 u (hold, drag aims) | Gameplay | :131 | yes "Grenade" |
| Special | **X** (Press; 4 / Q when `HudNewInput = false`; F / Q before 10-14) | Y | SPECIAL 116 u | Gameplay, Map | :142-151 | yes |
| Map | M (Hold, `TapLatch = 0.3` s: a tap latches it open, a hold over 0.3 s peeks, the next tap closes) | View / Select | MAP target = the HUD minimap card (tap toggles) | Gameplay (it becomes the effective Map context) | :153-163; InputProcessor setSource :279-309 | yes |
| SuperJump1-3 | 1 / 2 / 3 | D-pad ← ↑ → | tap a pin | Map only | :166-189 | no (fixed) |
| SuperJump4-9 | 4-9 | — (map cursor: right stick + A) | pin | Map only | :190-237 | no |
| SuperJump0 (own base) | 0 | D-pad ↓ | pin | Map only | :239-246 | no |
| Slot1 / Slot2 / Slot3 | 1 / 2 / 3 | D-pad ← / ↑ / → | HUD slot cards (tap) | Gameplay (Group "Slot") | :251-276 | yes "Primary / Secondary / Utility" |
| SlotNext | mouse wheel down (≤ 1 step per 0.08 s) | RB (wraps 1→2→3→1) | — | Gameplay | :278; HandleWheel :650 | no |
| SlotPrevious | mouse wheel up | — (LB slides since 10-14) | — | Gameplay | :288 | no |
| Reload | R | X | RELOAD 84 u | Gameplay, Map | :297 | yes |
| Zoom (ADS) | RMB hold (the ToggleAim setting makes a click toggle) | **L3 click toggles** (ToggleOn.Gamepad) | ZOOM 84 u (tap toggles) | Gameplay | :307-313 | yes "Aim" |
| Inspect | V | D-pad ↓ **tap**, which fires on release | INSPECT HUD button (112 px, after SETTINGS) | Gameplay | :319-324 | yes |
| Emote (or flag Drop) | B (it drops the CTF flag while you carry it: FlagCarry) | D-pad ↓ **held 0.3 s** (LongPress) | EMOTE HUD button below the map card | Gameplay | :331-338; FlagCarry.Drop | yes |
| Slide | C, LeftControl | LB | SLIDE 94 u (above SPECIAL) | Gameplay | :339-345 | yes "Crouch / Slide" |
| Melee | F | R3 | MELEE 84 u (above RELOAD) | Gameplay | :346-352 | yes |
| (sink only) | — | LT / RT are also bound to `Inkwave.Triggers`. They are sunk while Fire or Squid is enabled so that R2 does not activate tools. | — | | InputConfig `SinkOnlyButtons` :504; InputController.onCasAction :361 | — |

(src: lobby_camera/code/mirror/ReplicatedStorage.Shared.Config.InputConfig.lua, 10-18; TouchConfig sizes from gameplay_hud_new/build/input/pull/…TouchConfig.lua, 10-16)

Rollback switches (module attributes on InputConfig, read at load, so they apply on the next join):
- `GameplayNewInput = false`: no Emote / Slide / Melee, the Special back on F / Q / R3, LB cycles slots, no Left Alt.
- `HudNewInput = false`: the Special on 4 (Gameplay only, KeyGroups gate) and Q, and B always emotes.
- `MapLatch = false`: the map is hold-only.

### 2b. Keys read outside InputConfig

| Action | Keyboard / mouse | Gamepad | Touch | Context | Defined in | Rebind? |
|---|---|---|---|---|---|---|
| Score-Board | hold Tab | — (none: "every pad button is taken") | BOARD HUD button (toggles → `BoardToggled`) | match | MatchHud :2222 `KeyBinds.IsHeld("Leaderboard")` | yes, Hud row "Score-Board" |
| Lobby (leave the round) | L: the first press arms it ("Leave?", 3 s), the second sends RequestLeaveMatch; refused for 5 s in combat | — | — | match | MatchHud._hookLobbyKey :1292 `KeyBinds.Matches("Lobby")` | yes, Hud row |
| Free Cursor | hold LeftAlt (keyboard/mouse device only; Fire is suppressed meanwhile) | — | — | Gameplay | InputController.connectInput :452 / :471, refreshAltCursor :286 | yes, Hud row "FreeCursor" |
| Settings | K | Start / Menu | SETTINGS gear (112 px) | lobby and match (not while Busy) | InputRouting.Keys.Settings :38 (CAS 3050) | **no** (K is reserved in KeyBinds) |
| Ability 2 (SOON) | Z: shakes the HUD slot red only ("Refused") | — | — | match HUD | GameplayHUDNew :1213 | no |
| Admin bar | `\` (it also arrives gameProcessed: Roblox binds its keyboard UI navigation to `\`). While open: Up / Down history, Tab complete, Backspace, Esc, Ctrl | — | — | admins, anywhere | AdminController :790-816 | no (reserved) |
| Admin dashboard | `]` | while open: D-pad ← / → step, B back | lobby Admin badge / match row | admins | AdminDashboardConfig.Key :35; AdminDashboardController :360-376 | no (reserved) |
| Movement debug overlay | F6 (**not Studio-gated**) | — | — | anywhere | MovementController :115, :981 | no |
| Admin fly | Space up / LeftControl down / **LeftShift fast** (IsKeyDown, raw) | A up / L3 down / LT fast (Gamepad1) | JUMP goes up | while the Player attribute AdminFly is set (squid blocked) | FlyConfig Keys/Buttons; MovementController.flyKeyDown :320 | no |
| Emote wheel (while open) | 1-6 pick, B / Backspace close, click | right stick aims + A picks, B closes | tap an option | match | EmoteController NUMBER_KEYS :85, CAS :464 | no |
| Stage map (while open) | LMB on the hovered pin; on-screen X button (`StageMapScreen.Screen.Close`, a GUI button, **not** the X key) | A on the hovered pin; right stick cursor | tap a pin; a right-half drag swings the look | Map | MapController :1641-1650 | no |
| Slide fallback | C (only if `InputController.SlidePressed` doesn't exist) | | | | MovementController :966-978; SlideConfig.FallbackKey | — |
| Emote fallback | B (only if `EmotePressed` doesn't exist) | | | | EmoteController :704 | — |

### 2c. Lobby / menu bindings (Menu context; they never reach gameplay)

| Binder | Keys (keyboard / pad) |
|---|---|
| LobbyController.InputRouting (3050) | Deploy **F** / pad X / tap SPAWN (the lobby screen, while spawning is possible or queued; opens LoadoutSelect then deploys) · Back Backspace / B (Loadouts, LoadoutEdit, Shop, Inventory, Gamemodes, Pass) · TabPrev Q / LB, TabNext E / RB (Shop, Loadouts, Inventory) · Skin R / Y (Shop, LoadoutEdit) · Settings K / Start |
| EquipController / LoadoutSelect (3100, while open) | 1-9 and 0 pick tiles (V3); Q / E, LB / RB switch the category; Backspace / B back (Join mode); pad X = spawn / RespawnNow. (V2 legacy: 1-4 quick loadouts, S / Y save.) |
| Showroom.Input (3090) | LMB / RT fire · R / X reload · F / Y inspect · **V / D-pad ↑ = View** (cycles the showroom camera Front → Shoulder → Item) · Q / E, LB / RB items · Esc / Backspace / B exit |
| Menus (3100) | Backspace / B back · Q / E, LB / RB tabs · Return / KeypadEnter confirm · C / pad X cancel a queue (only while queued) · P pause, which is **not bound** in settings-only mode (`RotationConfig.Enabled`) (inferred: it is off live) |
| WeaponsScreenV2 (UserInputService) | Left / Right, Return / KeypadEnter, `/` |
| LobbyWalk (lobby plate, Menu context) | WASD / arrows, Space, pad A, sticks walk the plate; a right or left mouse drag on the open 3D area turns the camera (`AddMouseLook`, 180 px = 21.66° at sensitivity 1); a touch drag uses AddVirtualLook. No wheel zoom. |
| KeyBinds capture (3200) | the next key or MB1-3; Escape or the Roblox menu cancels; times out after 5 s |

(src: lobby_hud_new/build/code/InputRouting.lua 10-19; lobby_hud_new/build/before/EquipController.lua:488-561; lobby_camera/code/mirror/…Showroom.Input.lua:29-39; settings_inkshot/build/rebind/pull/…Menus.lua:1344-1393,1580-1592; lobby_camera/CHANGES.md)

### 2d. Gamepad: every button in Gameplay

| Button | Gameplay | Held map | Lobby / menus |
|---|---|---|---|
| A | Jump | Jump + pick the hovered pin (MapController reads A raw) (inferred: both happen) | GUI select / walk jump |
| B | Grenade (Hold) | — | Back |
| X | Reload | Reload | Deploy / Equip spawn |
| Y | Special | Special | Skin |
| LB | Slide | — | tab / category prev |
| RB | SlotNext (wraps) | — | tab / category next |
| LT | Squid (Hold / toggle) | Squid | — (sunk only while Squid is enabled) |
| RT | Fire | — | showroom fire |
| L3 | Zoom toggle | — | (admin fly: down) |
| R3 | Melee | — | — |
| View / Select | Map (tap-latch / peek) | Map | GUI auto-select is on only in Menu (InputController.applyContextSideEffects :336) |
| Menu / Start | Settings (InputRouting) | Settings | Settings |
| D-pad ← ↑ → | Slot 1 / 2 / 3 | Super Jump 1 / 2 / 3 | GUI navigation |
| D-pad ↓ | tap = Inspect, hold 0.3 s = Emote | Super Jump 0 (base) | GUI navigation |
| Left stick | Move | Move | walk / GUI |
| Right stick | Look | map cursor (MapCursor) | lobby look (menu look); emote wheel aim |

**Free gamepad buttons in Gameplay: none.** All 16 digital buttons and both triggers are used. The code says so itself:
- KeyHints :45 "every pad button is taken";
- the Lobby button is keyboard only for that reason (memory lobby-button.md).

The only ways to add a pad input today:
- a **LongPress** pair on a shared button (InputBindings allows one LongPress action plus one plain action on a pad button, `sharesByHold` :107);
- a **TapLatch**;
- a ToggleOn;
- moving an existing action.

### 2e. Touch controls

- **Round buttons** (TouchConfig.ButtonOrder, 9 with GameplayNew), anchored bottom-right, offsets in design units:

  | Button | Offset (u) | Size (u) |
  |---|---|---|
  | FIRE | (-266, -120) | 180 |
  | SQUID | (-441, -95) | 130 |
  | JUMP | (-91, -95) | 130 |
  | BOMB | (-441, -245) | 116 |
  | SPECIAL | (-91, -245) | 116 |
  | RELOAD | (-200, -272) | 84 |
  | ZOOM | (-330, -272) | 84 |
  | MELEE | (-200, -372) | 84 |
  | SLIDE | (-91, -372) | 94 |

  - Every button has a hit slop of 14 u.
  - 1 u = clamp(HUD touch scale, 0.35, 0.72) px.
  - DragLook (drags on the button also turn the camera): FIRE, SQUID and BOMB.
- **HUD buttons** are real GuiButtons:
  - MAP target: the minimap card, or a standalone column at (42, 84), 150 × 278; it toggles;
  - SETTINGS: 112 px gear;
  - INSPECT: 112 px;
  - EMOTE and BOARD: 112 px, below the map card. They exist only with the card.
- **Look drag:** 0.3°/px yaw, PitchScale 0.8, ButtonDragSlop 6 px.
- **Default Roblox touch controls** are off (`GuiService.TouchControlsEnabled = false`, MobileController header). The ControlModule is disabled by MovementController.
- **On the map:** MobileController dims Fire / SubWeapon / Zoom / Melee / Slide (:427-431). While splatted only MAP stays ("MapOnly").
- **No touch** for: Lobby, Free Cursor, Super Jump 4-9 (pins), slot cycling (the slot cards take taps instead).

(src: gameplay_hud_new/build/input/pull/…TouchConfig.lua; lobby_camera/code/mirror/…MobileController.lua:141-154,336-440)

### 2f. Aim assist (pad and touch only)

CameraController.applyLook :456-508; CameraConfig.AimAssist :263-301 (src: lobby_camera/code/new, 10-18).

- **Strength by device:** Gamepad 1, Touch 0.8, mouse/keyboard **never** (`AimSolver.deviceStrength`).
  - The admin "Auto Aim" power (Player attribute AdminAutoAim) gives mouse/keyboard the pad's assist at full strength.
  - The `AimAssist` setting (default on) applies to pad and touch only.
- **When it runs ("Aimed"):**
  - Pad: zoomed, firing, or steering (look ≥ 3°/s; it lasts 0.25 s after the look stops).
  - Touch: zoomed or firing only. A plain drag stays free.
- **What it does:**
  - Friction: look × lerp(1, 0.58, closeness × strength).
  - Tracking: share 0.42 (pitch × 0.7).
  - Magnet pull: rate 3/s, at most 10°/s × strength, pitch share 0.5, dead zone 0.4 studs, ramp 0.2 s.
- **Range and target cone:**
  - range = min(128, weaponRange × 1.15 + 8); default weapon range 48;
  - cone = clamp(atan2(4, d), 2.5°, 10°).
- It acts on `lookDelta` before yaw and pitch are integrated, so first person gets it the same way (one path).

---

## 3. Squid form and swimming: how they are entered (sprint collision)

- **Input:** the `Squid` action is a **Hold**:
  - keyboard LeftShift **and** RightShift, pad LT (trigger > 0.3), touch SQUID;
  - with the setting `ToggleSquid = true` (default false), any source's press toggles it instead (`InputProcessor.isToggle` :155, TOGGLEABLE_ACTION = "Squid" :130);
  - it is on in Gameplay **and** Map (you can swim with the map open).
- **Decision:** `Shared.Movement.SquidForm.WantsSquid` = squidHeld AND NOT fireWins AND NOT weaponBusy AND NOT blocked.
  - fireWins = (fire held OR pressed within `Movement.FireBuffer` 0.16 s) AND lastFirePress ≥ lastSquidPress ("most recent press wins").
  - Coming out (squid → kid) delays the first shot by `EmergeDelay` 0.07 s.
  - MovementController.computeWantSquid feeds it `inputDown("Squid")` and `inputDown("Fire")` (:240, :265-266) every PreSimulation step.
- **Swimming has no key of its own.** Squid form over own ink becomes SquidSwimming / SquidWallSwimming automatically (MovementEnvironment ink probe).
  - Top speeds: kid run 24, dry squid 11.6, swim 47.2 studs/s; swim jump 37.6 (PlayerConfig :99, :110, :121, :150).
- **Shift is fully taken in matches:** Squid (both Shifts), and the admin-fly "Fast" also reads LeftShift raw. A sprint on Shift therefore **collides** with Squid form.
  - KeyBinds' Squid row defaults are { LeftShift, RightShift } and the Settings hint says "Hold to swim as a squid".
  - Catalog's static fallback text for Squid is "SHIFT" (rebind CHANGES "Known limits").
- **Roblox Shift-lock:** InputController's header (:111) says it is disabled by the **place property `StarterPlayer.EnableMouseLockOption = false`**. No spec checks this, and Studio is not connected, so I can't verify it. Unverified.
  - In Gameplay and Map our CAS 3000 binding **sinks** Shift (Squid is enabled there), and the render step forces MouseBehavior every frame. Even with the option on, shift-lock could not toggle in a match (inferred).
  - In **Menu** (lobby) Shift is passed through, so a mouse-lock option would act there (inferred).
- **Camera:** squid form, swimming and Super Jump flights force third person (`FirstPerson.wanted(view, profile, flight, boomModifiers)`; CameraConfig.FirstPerson comment :302). The "Emote" and "Lobby" boom keys force it too (`ThirdPersonBoomKeys`).

---

## 4. Mouse lock, look deltas and sensitivity

**Lock: `InputController.onRenderStep` :490.** It is bound at `RenderPriority.Input` (100). CameraController runs later at `Camera + 1` (201, :774).
- `locked = effectiveContext == "Gameplay" and not (any SetCursorFree reason and device == "KeyboardMouse")`.
- While `GuiService.MenuIsOpen` is false it sets:
  - `UserInputService.MouseBehavior` = **LockCenter** when locked, Default otherwise;
  - `MouseIconEnabled = not locked and no SetCursorIconHidden reason`.
- The held or latched Map, Menu and Disabled are all "not Gameplay", so the mouse is free there.
- **Cursor-free reasons:**
  - UiScreens screens with `FreeCursor`: SplattedScreen, StageMapScreen, LeaderboardQuestsScreen, EquipScreen, and the Menu / Popup / Results / Settings layers (ScreenPolicy :69-114);
  - `"HudAlt"` (Left Alt held);
  - `"EmoteWheel"`.
  - A pad or touch device ignores them: they stay locked.
- `SetCursorIconHidden("StageMap")` hides the OS arrow over the open diorama map.
- Mouse look counts only while locked **and** the window is focused. Each frame: `processor:AddMouseDelta(UserInputService:GetMouseDelta())` :506-508.
- Released keys are dropped on WindowFocusReleased, TextBoxFocused and MenuOpened (`ReleaseAll`).
- `disableConflictingCoreGuis` (:513) turns off Backpack and PlayerList, so number keys and Tab are free of Roblox.

**Look integration** (InputProcessor; radians; yaw positive = turn left, pitch positive = look up):

| Device | Rate | Smoothing / curve | Code |
|---|---|---|---|
| Mouse | `0.120321°/px` × MouseSensitivity (GetMouseDelta already includes the player's own Roblox camera sensitivity) | none (raw delta). The device switches at ≥ 2 px. | AddMouseDelta :743 |
| Mouse drag, free cursor (lobby) | the same through `InputController:AddMouseLook` (only with SetMenuLook) | none | InputController :653 |
| Gamepad right stick | yaw `206.264806°/s`, pitch `137.509871°/s` × GamepadSensitivity | radial DZ 0.11 / 0.96; curve: m < 0.75 → 0.62 × (m/0.75)^1.6, then linear; low-pass λ 60/s (~16 ms); edge boost: past 0.93 for 0.16 s, yaw ramps +55 % over 0.3 s (timer cap 0.5, decays 3× faster) | Update :789; InputMath |
| Touch drag | `0.3°/px` yaw, ×0.8 pitch × TouchSensitivity | ButtonDragSlop 6 px | MobileController sink.AddLook :148 → AddVirtualLook :775 |
| Invert | `InvertY` flips pitch on every device | | lookSign :422 |

**Camera side:** `CameraController.onRenderStep` :624 calls `InputController:ConsumeLookDelta()` (+ the scripted `AddLook`), then `applyLook` :456:
1. delta × aim-assist friction × `lookScale`;
2. tracking and magnet pull are added;
3. yaw wraps, pitch is clamped to **-60.160568° .. +65.890146°** (CameraConfig.Pitch :56-59, Initial -5.73°).

- `lookScale` = the product of every `SetLookScale(key, s)`, damped at λ 8/s (Zoom.LookSmoothing). The keys: "Zoom" while aiming, "EmoteWheel" = 0, the admin spectate key.
- **First person uses the same yaw/pitch path.** `stepFollow` :510 runs the third-person rig, then `FirstPerson.compose(...)` eases to the eye when the blend > 0.
  - There is no separate FP sensitivity and no FP pitch limit.
  - The FP FOV is wider (+38° horizontal, 82 → 120, cap 125), so the same °/px feels slower on screen (inferred).
  - `GetZoomLookScale` :950 already uses the FP FOV for zoom matching (:954).
- **FP availability:** the CameraView setting ("Third" default / "First") is honoured **only in Studio**. `CameraConfig.FirstPerson.StudioOnly = true` (:319) and `FirstPerson.allowedView`. The InkShot Settings "Third Person Camera" row is Studio-only too (settings_inkshot PLAN D4 ★A).

**Sensitivity settings** (SettingsConfig, src: lobby_camera/code/mirror, 10-18; the InkShot GENERAL tab at InkShotLayout :96-114):

| Field | Default | Range | Notes |
|---|---|---|---|
| MouseSensitivity | 1 | 0.2-3 | one "Camera Sensitivity" row with per-device DeviceKeys |
| GamepadSensitivity | 1 | 0.2-3 | same row on a pad |
| TouchSensitivity | 1 | 0.2-3 | same row on touch |
| AimSensitivity (ADS) | 1 | 0.2-3 | look while zoomed = the FOV-matched zoom look scale × this (`AimSettings.LookScale`; WeaponController.applyPresentation → `SetLookScale("Zoom", …)`) |
| AimFovScale | 1 | 0-1 | share of each gun's zoom FOV kick (camera only) |
| ToggleAim | false | bool | a mouse click toggles Zoom (InputProcessor.isLatchSource :166) |
| InvertY | false | bool | |
| ToggleSquid | false | bool | |
| FieldOfView | 82 | 65-100 | horizontal, Hor+ |
| AimAssist | true | bool | pad / touch only |
| CameraView | "Third" | Third / First | First works in Studio only |
| CameraShake | 1 | 0-1 | |

Switch: the attribute `AimSettingsEnabled = false` on WeaponController.AimSettings ignores the three aim fields.
InputController re-applies the settings on `SettingsController.Changed` for the INPUT_SETTING_KEYS (:150): Mouse/Gamepad/TouchSensitivity, InvertY, ToggleSquid, ToggleAim.

---

## 5. Rebinding (InkShot Settings CONTROLS tab)

- **18 rows**, at most 2 keys each (main + spare), keyboard and MB1-3 only (`KeyBinds.ROW_SPECS` :265-291):
  - COMBAT: Fire LMB · Zoom RMB · Reload R · Melee F · SubWeapon G · Inspect V
  - MOVEMENT: Squid LShift / RShift · Jump Space · Slide C / LCtrl
  - EQUIPMENT: Slot1-3 = 1 / 2 / 3 · Special X
  - INTERFACE: Emote B · Map M · Leaderboard Tab · Lobby L · FreeCursor LAlt
  - "Hud" rows (Leaderboard, Lobby, FreeCursor) are read by their own readers through `KeyBinds.Matches` / `IsHeld`.
- **Not rebindable:**
  - pad and touch;
  - Move, Look, slot cycling, Super Jump 1-9 / 0;
  - the lobby keys (F, Backspace, Q / E, R, K);
  - the Equip frame's digits;
  - Z, `\`, `]`, F6.
- **Reserved keys** (`RESERVED` :123): Escape, K, F9-F12, Win / Meta / Menu / Print, `/` (chat), `\` (admin bar), `]` (dashboard), WASD and the arrows.
- **Clash rule D8:** a key belongs to one row; setting it moves it, and an emptied row gets its defaults back when they are free.
- **At runtime** (`InputController.applyKeyBinds` :423): release everything → `InputBindings.Rebuild(KeyBinds.InputOverrides())` → unbind and rebind every `Inkwave.<Action>`.
  - Rebuild is soft: clashing inputs are dropped and logged, a movement key is never taken, and a Super Jump digit on a non-Slot action gets the "Slot" gate.
- **Saving:** `KeyBindsController` sends `RequestSaveKeyBinds { Version = 1, Binds = Overrides() }` 1 s after the last edit, once the profile has arrived.
  - Only rows that differ from the defaults are stored.
  - The profile field `KeyBinds` arrived in **schema v12** (DataService.ProfileSchema / Migrations).
  - PlayerDataSync applies the stored binds unless local edits are unsent.
- **Switch:** the attribute `Enabled = false` on `Shared.Input.KeyBinds` restores the shipped keys at once; KeyBindsController becomes read-only.
- **Readers that follow `KeyBinds.Changed`:** InputController, Glyphs (`GlyphInputs`), KeyHints, HudKeycaps (`:RebindKeys`), MatchHud.
- `MaxActions = 24`: 6 rows are spare.

(src: teleport_inkshot/build/camera-input/after/KeyBinds.lua 10-16; settings_inkshot/build/rebind/CHANGES.md 10-15)

---

## 6. HUD key hints (where key text comes from)

- **`MatchHud.KeyHints.text(action, device)`:**
  - a rebound Hud row first, then `Catalog.key` (Glyphs, live InputConfig), then FALLBACK :33-50.
  - FALLBACK: Reload R / X, Settings K / MENU, Scoreboard / Board TAB / "", Map M / VIEW, Jump SPACE / A, Special X / Y, Lobby L / "", Ability2 Z / "".
  - ALIAS :53: Menu → Settings, Drop → Emote, Grenade → SubWeapon.
  - Touch always returns "".
- **Trythis key bar** (the live HUD, Design = Trythis):
  - four hints: SettingsBtn = Settings, BoardBtn = Scoreboard, GrenadeBtn = SubWeapon, LobbyBtn = Lobby (Trythis :902-907);
  - keyboard text = `ctx.KeyText` (KeyHints), else `KEY_TEXT` :86 = { Settings "K", Scoreboard "TAB", SubWeapon "G", Lobby "L" }. **D22: Settings shows the live K, not the frame's S, because S walks back;**
  - on a pad, Lobby and Scoreboard show no pad text, and Settings / Grenade flip to their buttons;
  - a held key brightens and dips its cap (`held` :1611 reads `HudKeycaps.keysFor`).
- **GameplayHUDNew ability row:** X (Special, `hook("SpecialPressed","X")` :1209), G (grenade), Z SOON (a raw read at :1213). The 10 s cooldown fallback is `GameplayHUDNew.Cooldown = 10` :110; GrenadeLockedUntil drives the grenade cooldown.
- **LoadoutSelect ability keys:** `Abilities = { "X", "Z", "" }`. Ability 3 has no key (EquipViewV3 :117, loadout_select/build/arrows/code 10-18).
- **`HudKeycaps.Caps`** :71-93: the caps that sink while their key is held. Lobby, Settings, Inspect, SubWeapon, Scoreboard, Map, Special, Emote, Slide, Reload, Melee, plus the Trythis KeyBar Settings / Grenade / Lobby caps.

---

## 7. First-person rework: which keys are FREE

### Keyboard / mouse, in the Gameplay context

- **Taken:**
  - mouse: LMB, RMB, wheel;
  - movement: W A S D, arrows, Space, LShift, RShift, LCtrl, C;
  - letters: F, G, R, V, B, X, M;
  - digits: 1 2 3, and 4-9 / 0 on the held map;
  - interface: Tab, L, LAlt, K, Z (SOON shake);
  - other: F6 (debug overlay), Esc, `/`, `\`, `]`.
- **FREE today** (bound by nothing in a match):
  - letters: **Q, E** (free since 10-16: "4 and Q are free"; E has been free since 10-07), T, Y, U, I, O, H, J, N, P (only the Menus pause key outside settings-only mode, so off live, inferred);
  - modifiers and system keys: CapsLock, RightAlt, RightControl, Return, Backspace (it closes the emote wheel or goes Back in menus only);
  - punctuation: Backquote (free because the Backpack CoreGui is off, inferred), Minus, Equals, LeftBracket, Semicolon, Quote, Comma, Period;
  - navigation: Insert, Delete, Home, End, PageUp, PageDown, keypad;
  - function keys: F1-F5, F8;
  - **MMB** (MouseButton3).
  - Digits **4-9 / 0** are free in Gameplay. The held map uses them, and a rebind there is auto-gated "Slot". The Emote wheel takes 1-6 while it is open; the Equip frame takes 1-0 while it is open.
- **Caveats:**
  - `InputProcessor.spec` pins **Q, E and Z as unbound** (teleport_inkshot/…/spec__InputCamera__InputProcessor__spec.lua:289, 299, 309). Binding them means editing that spec.
  - In the lobby Q and E are tabs (InputRouting / Menus / Equip), which is harmless in a match.
- **Roblox / system reserved:**
  - Escape (Roblox menu), `/` (chat), `\` (Roblox keyboard UI navigation plus our admin bar), F9 (console), F10-F12, Win / Cmd / Menu / Print (KeyBinds RESERVED);
  - F7 (Roblox CoreGui, MovementController :115 comment);
  - Tab and the backquote are only free because the PlayerList and Backpack CoreGuis are disabled (InputController :513);
  - Shift is Roblox's mouse-lock key if the place option is on (unverified, §3);
  - default camera keys (I / O zoom, arrows, PageUp / PageDown) are inert because the camera is Scriptable every frame (CameraController :636) (inferred).

### Per wanted action

| FP feature | Today | Collision? |
|---|---|---|
| View toggle 1st/3rd | none. CameraView is a Settings value (Studio-only); V = Inspect in matches, V = showroom View cycle in the lobby | V and C are taken. Free: T, H, Y, P, F5/F8, MMB, Q/E. **Pad: no free button** (a LongPress pair is needed, e.g. hold View/Select, but Select already has the Map TapLatch; or hold R3, which taps to Melee). **Touch:** a HUD button like INSPECT (`TouchConfig.HudButtonActions`). |
| Sprint (hold) | none (no sprint state; run TopSpeed 24) | **Left Shift = Squid** (and admin-fly Fast). Free keyboard options: CapsLock, Q, E, MMB, or a W double-tap (not expressible: movement keys can't be rebound). **Pad: L3 = Zoom toggle** (the classic sprint button); no free button. Touch: none; the stick edge (OuterDeadZone 0.9) could drive it (idea). |
| Crouch / slide | Slide exists: C / LCtrl / LB / SLIDE (Press). KeyBinds label "Crouch / Slide". No crouch-hold state | already bound; a hold-crouch would share C / LB (Press → Hold change) |
| Dash | none (Slide is the burst: 0.45 s, ×1.6, 1.6 s cooldown) | Q / E free on keyboard; pad full |
| Grapple / ability | X = Special, G = grenade, **Z = Ability 2 (SOON, HUD shake only)**, Ability 3 has no key | Z is the designed ability slot. Pad needs a button. |
| Vault (Space context) | Jump = Space / A / JUMP (Press); MovementController consumes JumpPressed | no new key: make it contextual on the Jump press |
| ADS (RMB) | Zoom = RMB hold (ToggleAim) / L3 toggle / ZOOM tap | already there; FP ADS can reuse `ZoomPressed` / `ZoomReleased` and `SetLookScale("Zoom")` |

---

## 8. Plugs in here

- **New InputConfig action** (ViewToggle "Press", Sprint "Hold", Dash "Press"): `InputConfig.ACTIONS`.
  - Add it inside the `if GAMEPLAY_NEW` block or behind a new load-time attribute switch (e.g. `FpInput`) (:330).
  - Add a field to the `ContextRules` type (:81-100) and to all 4 CONTEXTS tables (:372-446).
  - **Risk high:** an input shared in an overlapping context makes `InputBindings.claim` `error` at load (:142), and then there is no input at all. Run the InputCamera / CrossPlatform specs before pushing.
- **InputController:**
  - add a Signal to the controller table (:159-195);
  - add a branch in `onAction` (:207). Hold actions go through `fireEdge`; Press actions fire only on press;
  - document it in the header API.
  - Risk low.
- **Hold-or-toggle sprint:** `InputProcessor.isToggle` (:155) supports only `TOGGLEABLE_ACTION = "Squid"` (:130). Generalise it to a set and add a `ToggleSprint` field to `ProcessorSettings` (:77), SettingsConfig and `INPUT_SETTING_KEYS` (InputController :150). Risk medium (spec churn).
- **Pad button for a new action:**
  - use `LongPress = s` on a button whose plain action is enabled in the same context (InputProcessor.handleLongPress :374, as d-pad ↓ does: tap Inspect / hold Emote), or `ToggleOn = { Gamepad = true }` like Zoom;
  - **risk high:** every pad button is taken;
  - LongPress delays the plain tap to the release.
- **Touch:**
  - a round button needs `TouchConfig.BUTTONS` + `BUTTON_ORDER` (:47-130), TouchLayout zones, TouchView, MobileController `disabled.*` on the map (:427);
  - a HUD button needs `HudButtonActions` (:253) + TouchLayout / TouchView / MobileController tap (as `extraTap` :546);
  - **risk medium-high:** the right cluster already has 9 buttons and TouchLayout.spec checks overlaps on 21 screens.
- **Glyphs:** add a touch name (`TOUCH` table ~:190-208), or Tests/CrossPlatform/Glyphs fails. Risk low.
- **Specs to update:**
  - InputCamera/InputProcessor.spec: the exact `InputBindings.Actions` list (~:283) and the unbound pins (Q :289, E :299, Z :309);
  - CrossPlatform/Coverage: **no keyboard-only InputConfig action**, every action reachable on 3 devices;
  - CrossPlatform/Glyphs, TouchParity, TouchLayout;
  - InputCamera/KeyBinds (row count 18) and KeyBindsRuntime;
  - Hud/HudCues and HudText if caps change.
  - Risk medium.
- **Keyboard-only alternative** (the Lobby / Tab / Alt pattern): read the key raw (`UserInputService.InputBegan` + `KeyBinds.Matches(id, input)`) and add a `Hud = { "T" }` row in `KeyBinds.ROW_SPECS` (:265). This avoids Coverage and the pad problem, but gives pad and touch nothing. Risk low.
- **Rebind row in InkShot Settings:**
  - add a `ROW_SPECS` entry `{ Id, Label, Group = "MOVEMENT"|"INTERFACE", Hint }`. The CONTROLS tab builds itself from `KeyBinds.Actions` (InkShotLayout :151-153, :177-);
  - mirror it in `InkShotLayout.FALLBACK_BINDS` (:57-76, the read-only fallback);
  - stored binds hold only the diffs, so a new row needs **no schema bump** (inferred). Removing or renaming an id would fail `validateBinds` for stored profiles (inferred);
  - Risk low.
- **HUD key hints:**
  - `KeyHints.FALLBACK` / `ALIAS` (:33-53) for a new name;
  - `HudKeycaps.Caps` (:71-93) if a template cap exists;
  - the Trythis `hints` list (:902-907) and `KEY_TEXT` (:86) only if the Figma KeyBar gets a button;
  - GameplayHUDNew ability row (`hook(...)` :1209-1215) for Z / ability keys.
  - Risk low-medium (template-bound).
- **The view toggle itself:**
  - write `CameraView` through SettingsController (it persists via RequestSaveSettings), or add a session override that CameraController.stepFollow reads next to `FirstPerson.allowedView` (:537);
  - live games need `CameraConfig.FirstPerson.StudioOnly = false` (:319) and the Settings row un-hidden;
  - this **reverses the user's 2026-10-11 pick / D4 ★A**, so state it, dated, behind a switch.
  - Risk medium.
- **FP look feel:**
  - add `CameraController:SetLookScale("FirstPerson", s)` while `GetFirstPersonBlend() > 0`, if FP needs its own sensitivity (multiplies like Zoom; λ 8 easing);
  - pitch limits are shared (`CameraConfig.Pitch`).
  - Risk low.
- **Sprint on Shift** would mean moving Squid: InputConfig :115, the KeyBinds default, Glyphs / Catalog "SHIFT" text, onboarding / SwimHint texts and the touch layout. **Risk high**: it is the core Splatoon verb and the user's INKWAVE default.

---

### Unverified
- **The place property** `StarterPlayer.EnableMouseLockOption = false` is claimed only in InputController's header comment. Neither code nor spec checks it, and Studio is not connected.
- **No copies after these dates:**
  - InputController / InputProcessor after 10-18 13:21, KeyBinds after 10-16 16:51;
  - TouchConfig after 10-16;
  - TouchRouter / TouchLayout / TouchView after 10-14: I did not re-read them; their numbers come from TouchConfig and the MobileController header.
- **The gamepad Start / Menu button** may be owned by Roblox's own menu on consoles. InputRouting binds it, but no live pad check is recorded.
- **Pad A on the open map:** whether it both jumps (Map context Jump = true) and picks the hovered pin (MapController reads A raw).
- **P (Menus pause):** whether it is bound live. It depends on `RotationConfig.Enabled`, which I inferred from the Menus code.
- **The backquote** and the default camera keys being free (inferred from Backpack off and a Scriptable camera).
- **The Trythis Grenade cap on a pad:** memory D21 says it shows "RB", but Glyphs gives "B" for ButtonB (SubWeapon). Not checked live.
- **`GuiService.TouchControlsEnabled = false`:** taken from the MobileController header, not traced line by line.
- **CameraView "First" in live games:** it is always blocked (`StudioOnly`). Verified in code, never seen live.

### Risks
- **No free pad button.** Any new pad action needs a LongPress / TapLatch / ToggleOn share or displaces an existing one. L3 = Zoom is where a classic sprint would go.
- **Shift = Squid.** The most common FPS sprint key collides with the game's core verb. Admin fly also reads LeftShift / LeftControl / L3 / LT raw.
- **The strict load check in InputBindings:** one bad table entry errors InputController at require, and the client then has no input. InputConfig is frozen and its attribute switches apply only on the next join.
- **Specs pin the exact action list and Q / E / Z as unbound.** Coverage forbids keyboard-only actions, so every new action needs pad and touch too, or must be read raw outside InputConfig.
- **V is Inspect** (and the showroom's View cycle), so it can't be the view toggle without moving Inspect.
- **First person is Studio-only by the user's decision** (2026-10-11, D4 ★A). Emote and Lobby force third person, and squid / swim / Super Jump do too. A fast-movement FP mode would flip back to third person whenever squid is held (Shift).
- **The touch right cluster is full** (9 buttons at the kill-feed band edge). TouchLayout.spec guards overlaps; new buttons may need relayout.
- **Mouse look is raw** (no smoothing). FP's wider FOV (+38°) changes the felt speed at the same °/px. Aim assist is pad / touch only, which is a fairness choice the user made (2026-10-11).
- **Left Alt / menus free the cursor and suppress Fire.** FP code must not set MouseBehavior itself, because InputController rewrites it every render step.
- **F6 toggles the movement debug overlay for every player** in live games (not gated). It is not an option for new binds.
- **The d-pad ↓ tap / hold split** delays Inspect to the release. Another LongPress pair adds 0.3 s latency to its hold action.
