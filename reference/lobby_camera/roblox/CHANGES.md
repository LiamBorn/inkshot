# Lobby camera = Roblox's own camera (WIP place, 2026-11-03)

> Fix the camera movement in the lobby, have it be a traditional Roblox movement.

The lobby (the walkable plate before a match) now uses the stock Roblox PlayerModule camera. The match camera is
unchanged. This replaces the 2026-10-18 "match camera in the lobby" pick, which stays one attribute away (see
Rollback). The 10-18 free mouse and unarmed walkers are kept.

## What it does now

- **Camera style "Roblox"** is the new default (`LobbyWalk.Tuning.DefaultStyle`). The walker's Humanoid is the
  `CameraSubject` and the CameraType is Custom, so everything is stock Roblox:
  - Mouse: right-drag orbits (the cursor holds still while dragging), the wheel zooms, and I / O zoom.
  - Keyboard: the Left / Right arrows turn the camera. Up/Down and W/A/S/D walk; the arrows no longer strafe in
    this style.
  - Camera mode: Classic / Follow, from the player's own Roblox setting (StarterPlayer is UserChoice).
  - Touch: one-finger drag orbits, pinch zooms.
  - Gamepad: the right stick orbits and R3 steps the zoom.
  - Walls: Roblox's occlusion (Zoom / Popper) keeps the camera in front of them.
- **The mouse stays free** (the 10-18 pick). The closest zoom is `RobloxMinZoom` = 4 studs, which is above Roblox's
  1-stud first-person snap; that snap would lock the mouse and block the lobby buttons. The farthest zoom is the
  player's own `CameraMaxZoomDistance` (StarterPlayer 128).
- **Look:** FOV 70 (Roblox's default). The focus sits on the kid's head (3.4 studs above the feet), set through
  `Humanoid.CameraOffset` (−1.1). A new walker's first frame starts 12.5 studs behind it, looking 14° down; after that
  the player steers it.
- **Holds:** the frame holds (CameraType Scriptable, so Roblox's camera stops and takes no input) in these cases:
  - a menu is over the lobby (Inventory, Settings, the bundle card…);
  - the editor / shop preview is up;
  - the weapon showroom is open;
  - an admin spectate is on (Player attribute `AdminSpectate`);
  - the walker has gone (a deploy).

  When the hold ends, the camera carries on facing the same way. If something else flips the CameraType while
  Roblox's camera runs, LobbyWalk just switches it back without moving the view.
- **Deploy:** same hand-over as before. CameraController goes Scripted → Follow with its blend, and the old
  CameraSubject, the player's zoom range (0.5 / 128) and CameraController's Scriptable forcing are all restored.
- **Touch stick:** `WalkTouch:SetCameraSink(true)` puts an invisible Active `StickZone` frame over the stick's area.
  It takes the thumb itself through its own InputBegan (like Roblox's TouchThumbstick) and sinks it, so Roblox's
  touch camera only sees the other fingers. It shows only while touch was the last input.
- **First person / CameraView:** the lobby stays third person whatever the setting, as before. CameraController is
  Scripted in the lobby, so `GetFirstPersonBlend()` is 0 and no FPS arms appear. The P toggle only acts in Gameplay.
  The setting applies once deployed (checked: CameraView First → FP in the duel).

## Code (all additive; checksum = (h*31+byte) mod 2^32)

| Script | Before | Now |
|---|---|---|
| Controllers.CameraController | 46125 / 2263249657 | 47882 / 1290726921 |
| Controllers.InputController | 35736 / 3588695793 | 37390 / 2937485054 |
| Controllers.LobbyController.LobbyWalk | 41504 / 1990294526 | 56836 / 387180914 |
| Controllers.LobbyController.LobbyWalk.WalkTouch | 5732 / 3210942310 | 8076 / 1077325263 |
| Tests.Lobby.LobbyCamera.spec | 9395 / 1079279483 | 14604 / 2322328483 |

- `CameraController:SetRobloxCamera(key, on?)`: while any key is set and the mode is Scripted, the controller stops
  forcing `CameraType = Scriptable` (it still tracks the pose for the blend). Every other mode is unchanged.
  `GetDebugState().RobloxCamera`.
- `InputController:SetRobloxMouse(reason, on)`: while any reason is set and the mouse isn't locked (not Gameplay),
  the controller stops writing `MouseBehavior`, so Roblox's RMB `LockCurrentPosition` isn't fought every frame.
  Gameplay's LockCenter is still written.
- LobbyWalk:
  - adds the "Roblox" style, `stockFocusLift` / `robloxOffset` / `robloxPose` / `zoomRange` (pure) and Tuning
    `Roblox*`;
  - extends `GetState()` with `RobloxRunning`, `CameraType`, `RobloxZoom` and `Fov`;
  - makes `Turn(dx)` rotate about the focus.
- Local copies: `before/` (live at the start), `new/` (pushed), `pull/` (read-only snapshots). Lobby HUD
  (HudPolished / HudCorner) not touched.

## Rollback (`rollback.lua`)

- `CameraStyle = "Match"` on `LobbyController.LobbyWalk`: the 2026-10-18 match camera.
- `CameraStyle = "Orbit"`: the 2026-10-12 orbit camera.
- Remove the attribute: back to Roblox's camera.
- Tuning attributes: `RobloxMinZoom` (0.5 allows first person and its mouse lock) and `RobloxMaxZoom`.
- The style is read at each walk start, so re-enter the lobby after changing it.
- Full rollback: push `before/` back.

## Verification

- **Specs:**
  - Lobby: 768 passed / 0 failed / 1 skipped; LobbyCamera 15/0 (4 new tests); Settings 264/0.
  - InputCamera: 206/1. The one failure, `KeyBindsRuntime` "HudKeycaps press their caps…", is the known stale spec
    from the 10-28 HUD cleanup (it also failed on 2026-11-03 02:27Z, before this work).
- **Playtest 1 (00:47–01:02 UTC):**
  - In the lobby: Custom on the walker Humanoid, CameraController Scripted + RobloxCamera, mouse Default with the
    icon on, zoom 4 / 128, start distance 12.5, FOV 70.
  - RMB held 38 + 63 frames: Roblox's camera took it as an orbit drag (`LockCurrentPosition` every held frame,
    cursor drift 0, InputController didn't fight it). The yaw itself couldn't move: Studio's virtual mouse sends
    every MouseMovement with `Delta = (0, 0)`, free or locked, so no delta-based orbit can be driven from MCP.
  - The Right arrow turned the camera 97.5° in 1.24 s through the same rotation path, with no strafe.
  - Wheel: 4 notches down zoomed 12.5 → 71.4 studs; 12 notches up stopped at 4.00 with the mouse still Default.
    The focus measured 3.40 above the feet.
  - W for 1.58 s walked 25.6 studs along the camera's forward (dot 1.000); the camera didn't swing (Classic).
  - A plain left click on INVENTORY opened it, and the camera held while it was open. Backspace brought Custom
    back at the same yaw (−39.24°).
  - Deploy (Duels1v1): the walker left and the frame held, then CameraController Follow with its blend; RobloxCamera
    cleared, zoom 0.5 / 128 restored, LockCenter. The match was in first person (CameraView First, FOV 88.5), the
    same as before.
  - L back to the lobby: Custom on the new walker, Default mouse, 4 / 128, FOV 70. No script errors.
- **Playtest 2 (01:03–01:08 UTC, after the resume fix):**
  - The bundle card held the camera.
  - DevBridge `Turn 120` gave −42.00°, kept by Roblox's camera.
  - An outside `CameraType = Scriptable` was switched straight back to Custom at the same yaw. In playtest 1 that
    case had restored a stale pose.
  - Showroom open → held; CloseRoom → Custom at the same yaw, FOV 70, zoom 12.5.
- **Captures:** `captures/01_lobby_roblox_camera.jpg` and `captures/02_match_camera_unchanged.jpg`.

## Not checked live

- A real mouse's RMB orbit turning the view: the Studio harness can't send mouse deltas. Try it by hand.
- Touch: the stick zone sinking and drag / pinch. Studio MCP can't send touches. The routing copies Roblox's own
  TouchThumbstick (an Active frame, InputBegan with state Begin).
- Gamepad right stick and R3.
- A touch laptop (the zone only shows while touch is the last input).
- A real second player; a published server.
