# Mobile gameplay fix — 2026-11-03

User: "Fix the Gameplay when a user tries to play on Mobile … A player should be able to Fire, Go in Squid Mode, Aim,
Teleport, and switch through all their different weapons & Abilities. If I'm missing anything else please include it."

Reference recording: `video/mobile_recording.mp4` (iPhone, 5.9 s, TDM on Tidewater). Contact sheets every 0.1 s:
`sheets/s_0-3.jpg`, `sheets/s_3-6.jpg`.

## What the video shows

The touch controls (stick, FIRE, SQUID, JUMP, BOMB, ZOOM, RELOAD, SPECIAL, MELEE, SLIDE, EMOTE, BOARD, INSPECT, gear)
appear for **one frame** each time the screen is touched (0.3, 1.3, 2.0, 2.9, 3.8, 5.0 s), then the HUD snaps back to
the PC layout ("Settings K · Leaderboard TAB · Grenade G · Lobby L", gun cards bottom-right, no buttons). Nothing can be
fired, swum, aimed, thrown or opened, because the buttons are gone before a thumb can use them.

## Cause

`InputController` picks the device (KeyboardMouse / Gamepad / Touch) from the latest input, and every screen (HUD,
touch layer, map, menus, aim assist) follows it. During a match it also locks the mouse to the screen centre
(`MouseBehavior = LockCenter`) every frame and reads `GetMouseDelta()`.

A phone has no mouse, but Roblox moves an emulated one with every touch and with the centre lock. Those fake
`MouseMovement` events / mouse deltas count as keyboard/mouse activity, so the device flipped back to KeyboardMouse
within a frame of every touch (`MobileController` shows the controls on the touch itself, hence the one-frame flash).
Roblox's own docs warn that the last input type thrashes like this, and its PlayerModule switched to
`UserInputService.PreferredInput` in 2025 for the same reason.

## Fix (live in WIP Studio, checksum-verified)

| Script | Change |
|---|---|
| `ReplicatedStorage.Shared.Config.InputConfig` | `Touch.DeviceGuard` (on) and `Touch.MouseEchoSeconds = 0.75`; rollback attribute `TouchDeviceGuard = false` |
| `…Controllers.InputController.InputProcessor` | `SetHardware({Mouse, Keyboard})`: without a mouse, mouse input never switches the device or turns the camera; without a keyboard, keys never switch; with a mouse (touch laptop / tablet + trackpad) mouse input within 0.75 s of touch activity is the touch's echo. `NoteDeviceActivity(type, mag, now?)` stamps touch activity. `SetHudAction(action, down, now)`: a HUD button's hold from its own source, device unchanged |
| `…Controllers.InputController` | hardware read every frame (`MouseEnabled` / `KeyboardEnabled`); **no centre lock while Touch is the device**; touch began / changed / ended stamp activity; first device prefers `PreferredInput`; `PreferredInput` turning Touch makes Touch the device; `:TapAction(action, hold?)`; Studio-only `DevHardware = "Phone"` attribute (plays a phone's hardware in playtests; ignored live) |
| `…Controllers.UIController.MatchHud` | the HUD's Grenade action (Ink Grenade ability icon, PC "Grenade G" hint) = `InputController:TapAction("SubWeapon")` |
| `ServerStorage.Tests.InputCamera.InputProcessor.spec` | 4 new cases: phone hardware keeps Touch; touch-echo window; keyboard-only tablet; HUD tap holds without touching the device |

Second bug found while testing: **the Ink Grenade ability icon never threw, on any device.** The icon fired
`SubWeaponPressed` / `SubWeaponReleased` directly, but `SubSpecialController` keeps its aim only while
`IsDown("SubWeapon")`, so the aim was dropped the next frame and the release threw nothing. It now holds the action
for 0.1 s through the input processor like a tap of G.

Local copies: `build/before/` (as pulled) and `build/after/` (as pushed). Checksums ((h*31+byte) mod 2^32):

| File | before | after |
|---|---|---|
| InputConfig | 3195665017 | 3571600716 |
| InputProcessor | 1902805285 | 1941637800 |
| InputController | 2937485054 | 2764343693 |
| MatchHud | 1640088117 | 2572131781 |
| InputProcessor.spec | 32907634 | 1963803178 |

## Checked in a Studio playtest (phone hardware via `DevHardware = "Phone"`, touches through MobileController's DevBridge)

- Device stays **Touch** through lobby → loading → match; touch controls in Full mode; mouse not locked.
- Studio's real mouse moving and clicking (standing in for the phone's emulated mouse) never flipped it back.
- FIRE: 8 shots in a 0.8 s hold. SQUID: swim state while held, kid on release. ZOOM: tap on / tap off.
- Look: a 180 px drag turned the camera 54° (0.3°/px as configured).
- Gun cards: tapping card 2 switched to the Ink Pistol (ActiveSlot 2).
- BOMB: arc while held, grenade thrown on release (ink 100 → 50, cooldown set).
- SPECIAL: Tidal Slam used (charge spent, 10 s lock).
- MAP: a tap on the minimap opens the stage map (combat buttons greyed, pins shown); a pin pick Super Jumps
  (state 1 → 10 → 11 → 2 → 1) and closes the map; controls come back.
- Ink Grenade ability icon (after the fix): a click on it threw the grenade (ThrowSeq 0 → 1, server cooldown set).
- Not checkable in Studio: a real finger on a real phone. The scripted mouse click on a map pin missed the pin twice
  (0 activations recorded), so the pin's own button was exercised through MapController's pick path instead.

Specs after the push: CrossPlatform 92/0/1; InputCamera 213/1 (the stale KeyBindsRuntime case below); Hud 710/2 (the
same stale case, matched by name, and HudScreens' CombatText "shoulder" case, which only fails when the Edit camera
points straight up: 30/30 once it was levelled).

## Testing on a phone-like setup in Studio (recipe)

1. Play, then on the Client: `Controllers.InputController:SetAttribute("DevHardware", "Phone")` (Studio only).
2. Join: `MatchmakingController.DevBridge:Invoke("Join", "QuickTeamDeathmatch")` (respawns + teammates for Super Jump;
   Duels are elimination rounds). Freeze bots first with a temp server Script: `BotService:SetFrozen(true)`.
3. One scripted touch makes Touch the device (Studio's PreferredInput is KeyboardAndMouse; a phone's is Touch):
   `MobileController.DevBridge:Invoke("Touch", "Began"/"Moved"/"Ended", id, x, y)`; `"Center", name` gives a control's
   spot (Fire, Squid, Zoom, SubWeapon, Special, Map, Look, StickIdle); `"Inspect"` gives Device / Mode / FireDown…
4. HUD taps (gun cards, ability icons, map pins) are real GuiButtons: `user_mouse_input` with `instance_path` works
   once the device is Touch (the mouse is no longer locked then).

## Not changed (noted for later)

- **No way back to the lobby mid-match on touch.** PC uses the "Lobby L" hint, which is hidden on touch, and the
  settings panel has no leave option; a phone player can only leave from the death screen's LOBBY or at match end.
  A touch LOBBY button (with a tap-again confirm) is a follow-up.
- Cosmetic: the minimap card still reads "M MAP" on touch; the version line ("v0 (BETA) • US • 8ms") overlaps the gun
  cards at the bottom centre on touch.
- Pre-existing, unrelated spec failure: `InputCamera/KeyBindsRuntime` "HudKeycaps press their caps…" expects a Reload
  key cap that the 10-28/29 HUD cleanup removed.

## Rollback

Set the attribute `TouchDeviceGuard = false` on `ReplicatedStorage.Shared.Config.InputConfig` (next join): the device
rules before 2026-11-03 come back. Or paste `build/before/*` back over the scripts.
