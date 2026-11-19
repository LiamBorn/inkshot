# Lobby camera = the match camera, free mouse, no gun (WIP place, 2026-10-18)

## The user's requests

1. > Fix the camera movement within the lobby to match how the gameplay looks

   The user first picked "mouse locked like a match" (Left Alt to click the menu). That was built and pushed, then
   replaced the same day by request 2.
2. > Make it so that a user doesnt have a gun equipped in the lobby.
   > 1. It should just be free mouse allowing a user to be able to interact with all buttons.

## What was different before

The walkable lobby plate (reference/lobby_plate, 2026-10-12) had its own orbit camera (`LobbyWalk.WalkCamera`):

| | Lobby (before) | Match |
|---|---|---|
| Distance | 15 studs from the focus, wheel zoom 8-26 | boom 18 (Kid), no zoom |
| Height | looks at a focus 3.6 above the feet (chest) | pivot 7.4 above the feet, lens +0.6, looks along the aim (avatar low in frame) |
| Start pitch | -14° | -5.7° (Pitch.Initial) |
| FOV | fixed 60° vertical | the FieldOfView setting (82° horizontal = ~52° vertical at 16:9, Hor+) |
| Follow | exponential focus ease (lambda 16) | FollowRig springs with 72 % velocity feed-forward, strafe look-ahead, hop / fall / landing-dip springs |
| Collision | one ray against the plate's Base / Props | the soft 15-ray probe, pivot and lens safety tests |
| Turning | drag 0.35°/px, own right-stick rate | MouseSensitivity setting, invert, pad curve / edge boost, touch sensitivity |

The local avatar held the selected loadout's primary. Other walkers held their combatant's equipped weapon (a display
puppet without `WeaponId` falls back to the record's weapon, and without a model it shows the placeholder gun).

## What it does now

- **The lobby camera is CameraController's Follow camera.** `LobbyController.LobbyWalk` (camera style "Match", the
  default) hands the local walker's root to `CameraController:SetSubject(root)`, form "Kid", boom key "Lobby" = 0 studs
  (in `CameraConfig.FirstPerson.ThirdPersonBoomKeys`: always third person), `SetMode("Follow", true)` = a cut. So
  height, distance, framing, FOV setting, springs, collision and pitch limits are the match's. Walking is relative to
  the camera's aim (`GetYawPitch`).
- Before this visit's walker exists, the camera shows the match camera's resting frame behind the spawn pad
  (`LobbyWalk.padPose`, spec-checked against FollowRig). When the walker goes (a deploy) the camera goes Scripted and
  holds; `Stop` hands it back with the same Scripted -> Follow blend as before.
- **Free mouse.** The cursor is never locked in the lobby, so every lobby button works with a plain click. The input
  context stays Menu. To turn the camera:
  - drag with either mouse button on the open 3D area: `InputController:AddMouseLook(pixels)` at MouseSensitivity /
    InvertY (180 px = 21.7° at sensitivity 1);
  - drag a finger the thumbstick didn't take: `InputController:AddVirtualLook` at TouchSensitivity;
  - the pad's right stick, with the match's curve.

  Look input only counts while `InputController:SetMenuLook("LobbyWalk", true)`, i.e. while walking is allowed (lobby
  screen up, nothing over it, not deploying, avatar shown, showroom closed). A click that lands on a GUI never turns
  the camera. There is no wheel zoom (the match has none).
- **No gun on the plate.** Every walker's display puppet is created with the new `DisplayOptions.Unarmed = true`: no
  gun model, the placeholder hidden, and `KidPoser` `Unarmed` replaces the weapon-hold layer (`unarmedArms`). Both
  arms hang alike and swing opposite with the gait, with matching elbows. Nothing reaches for a gun
  (`carryWeight` / `supportWeight` 0). This applies to the local avatar and to every other player on the plate.
  `PuppetAnimator:Reset` clears it, so a pooled puppet is armed again for its next owner. Match puppets never set it.
  The backpack (ink tank) is still worn.
- The plate's invisible edge wall never pushes the camera in: LobbyWalk tags the plate's `Walls` folder
  `CameraConfig.Collision.PassTag` ("CameraPass", client only), and CameraController excludes tagged instances.
- Showroom: `Suspend` sets CameraController Scripted itself (the room then leaves the mode alone); the step after
  `Resume` cuts back to following the walker.
- `Turn(dx)` (DevBridge "Turn") = `CameraController:AddLook(-dx * 0.35°)`.
- `UiScreens.ScreenPolicy` and `Tests.UIKit.UiScreens.spec` are back to their original sources (2828751578 /
  596138557). The locked-mouse build had set `LobbyScreen` `FreeCursor = false`; that was reverted.
- The pedestal fallback (`LobbyView`, only shown when there is no plate) is unchanged and still holds the gun.

## Files (live checksums)

| Script | Before (2026-10-18 start) | Now |
|---|---|---|
| LobbyController.LobbyWalk | 2585029593 | 1990294526 |
| InputController | 355479270 | 3588695793 |
| InputController.InputProcessor | 3040662443 | 1902805285 |
| CameraController | 3026260036 | 1114629606 |
| CharacterVisualController | 1061960314 | 2108529781 |
| Shared.Characters.KidPoser | 1353804323 | 201539133 |
| Shared.Characters.PuppetAnimator | 991824471 | 4025802440 |
| Shared.Config.CameraConfig | 1907323707 | 740440295 |
| UiScreens.ScreenPolicy | 2828751578 | 2828751578 (unchanged) |
| Tests.UIKit.UiScreens.spec | 596138557 | 596138557 (unchanged) |
| Tests.Lobby.LobbyCamera.spec (new) | — | 1079279483 |

Local copies: `before/` (live sources at the start), `code/new/` (pushed), `code/mirror/` (read-only snapshots).
API additions (all additive): `InputController:SetMenuLook(reason, on)` / `:AddMouseLook(pixels)`,
`InputProcessor:SetMenuLook(on)` / `:IsMenuLook()`, `CameraController:AddLook(yaw, pitch?)`,
`CameraConfig.Collision.PassTag`, `CharacterVisualController` `DisplayOptions.Unarmed`, `KidPoser` `Params.Unarmed`.

## Rollback

- Camera: attribute **`CameraStyle = "Orbit"`** on `StarterPlayerScripts.Client.Controllers.LobbyController.LobbyWalk`
  (read at each walk start: re-enter the lobby) = the 2026-10-12 orbit camera (drag + wheel).
- Gun: attribute **`LobbyGun = true`** on the same module = the local avatar holds its loadout's primary again
  (other walkers stay unarmed).
- Full: restore every file from `before/` and delete `Tests.Lobby.LobbyCamera.spec`.

## Verification

- Specs after the second push: Lobby/LobbyCamera 11/0 (new: menu look, free lobby cursor, third-person key, pass
  tag, style switch, pad pose = FollowRig rest, unarmed standing / running / reset), Lobby/LobbyPlate 23/0,
  InputCamera 195/0, UIKit/UiScreens 15/0, Avatars 54/0/1, Characters 204/0/1. Full suite 6057 passed / 1 failed /
  93 skipped; the failure is the known Maps/TidewaterPlaza "TestingMap validates without errors" (map content).
- Live playtest 1 (the locked-mouse build, ~17:00 UTC): match Follow camera on the walker (Boom 18, pivot 7.4 above
  the feet, FOV 52.1, pitch -5.73); W after a scripted 105° turn walked 15.3 studs along the camera's forward (dot
  1.000); the camera's ground probe saw the plate; `CameraPass` tagged exactly `Workspace.LobbyPlate.Walls`. Stopped
  from outside.
- Live playtest 2 (this build, 17:25-17:29 UTC):
  - Lobby: MouseBehavior Default, cursor shown, context Menu, CameraController Follow on the walker (Boom 18, FOV
    52.1). The one display puppet: no gun model; placeholder parts WeaponBody / Barrel / Canister at
    LocalTransparencyModifier 1.
  - Bundle card closed: walking on, menu look on, mouse still free.
  - Right-drag 180 px on the open 3D area: yaw -21.66° (turned right), cursor free throughout.
  - Real left click on `LobbyScreen.Screen.Hotbar.Categories.InventoryBtn`: the Inventory opened, the camera didn't
    turn, look switched off underneath; Backspace closed it.
  - F opened the EquipScreen (LoadoutSelect). DevBridge Action "Deploy": Follow on the walker -> Scripted hold
    (walker gone, 2.2 s) -> subject = the character (3.3 s) -> Follow with the blend (3.6 s) -> done (4.4 s). In the
    match: context Gameplay, mouse LockCenter (unchanged), phase Playing.
  - L pressed to go back to the lobby; the playtest was stopped from outside (a Studio HangMonitor timeout 6 s before
    the stop) before the lobby return could be read.
  - No script errors from any changed module in either run.
- Not checked live: the lobby return after L in this build (same start path as the join that was checked), the
  unarmed arm swing by eye (no captures), the camera at the plate's edge with the wall behind it, the showroom,
  touch and gamepad, a real second player on the plate, a published server.

## 2026-11-03: superseded by Roblox's own camera

User: "Fix the camera movement in the lobby, have it be a traditional Roblox movement." The lobby now uses the stock
Roblox camera (LobbyWalk style "Roblox", the new default). The match camera described above is the rollback:
`CameraStyle = "Match"` on LobbyController.LobbyWalk. Record: `roblox/CHANGES.md`.
