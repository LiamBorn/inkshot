# Stream D: the room (PLAN §§3–5, 7; S2, S7–S9, S17), 2026-10-08

Studio `8248b112-…` (place WIP), Edit mode only. No playtest was started or stopped. Every script write used the
checksum protocol (`code/checksum.py` rule). `ChangeHistoryService:TryBeginRecording` returned **nil** for most writes,
so those have no undo waypoint (per the rules I carried on). No recording was left open. Lighting was changed only
during the Edit-mode captures and was then restored exactly (checked property by property, children included).

## What changed

| Where | What | Checksum before → after |
|---|---|---|
| `…LobbyController.Showroom` | The lead's stub is replaced by the real room. **The API and types are unchanged.** Extras: `Showroom.describe(room)` for debug state, plus an optional `room:Preload({BundleId, Items})` (stream C already calls it when the card opens) | 1943147917 → **2141358972** |
| `…Showroom.Transition` (new) | TV-on / TV-off overlay. Its own ScreenGui `ShowroomTransition`: DisplayOrder 71, IgnoreGuiInset, ScreenInsets None. A pure timeline `sample(kind, t, reduced)`. Reduced motion (`UiFx.IsReducedMotion`) gives a plain fade | new → 779562540 |
| `…Showroom.Scene` (new) | Clones `ReplicatedStorage.Showroom.Room` at (0, 3000, 0) and applies the lighting preset. It parks the Atmosphere and the lobby Sky, uses the room's grey StudioSky, and turns off Bloom / SunRays / DOF. Pure `preset` / `capture` / `restorePlan`; `wallPoint` gives the aim point | new → 1479976299 |
| `…Showroom.Camera` (new) | Rig for the Shoulder / Front / Item views: 0.6 s Quint Out glides, the match FOV (FieldOfView setting → vertical, as in CameraController), the match recoil and shake (`CameraController.CameraEffects`), and an inspect dolly | new → 1819021016 |
| `…Showroom.Character` (new) | Display puppet (own UserId, item + skin, ink) that aims at the cursor's point on the back wall. Procedural Draw / Inspect / Reload. Shots leave from the measured barrel tips (stream A's numbers) | new → 1488913071 |
| `…Showroom.Motion` (new) | Pure keyframes: Draw 0.6 s, Inspect 3 s, Reload = `Magazine.ReloadTime` (aim override, body yaw, gun pose) | new → 2040158195 |
| `…Showroom.Gun` (new) | Pure fire loop on WeaponConfig, covering auto, burst (ShooterRules), pellets, semi-auto (FireBuffer), charge (ChargerRules), rocket and the magazine. Also auto reload (AutoReloadDelay), empty click, and SwitchTime after a draw | new → 1092875808 |
| `…Showroom.TestFire` (new) | Draws shots with the match's own visuals: `ProjectileRenderer:Spawn` ("Shot" / "Rocket"), `PlayBeam` and laser for the sniper, `PlayImpact` / `PlayExplosion`, `FXController:Play("MuzzleSplash" / "PaintImpact")`, and `FeedbackMap.shotCues` → `AudioController`. Reload and charge cues too. **No remote, no damage, no WeaponController.** These units are required on first use, so loading LobbyController doesn't pull in FXController's graph | new → 577957089 |
| `…Showroom.Splats` (new) | Back-wall splats in the player's ink, pooled at 30, oldest reused. Pop 0.08 s, 3 s life, 0.6 s fade. Uses the InkSplatterScreen art. Also Celebrate's rarity flash | new → 2040599783 |
| `…Showroom.Turntable` (new) | Item Only: `WeaponModels.clone(item, skin)` at ItemPoint in exact profile (the guns' 16° yaw is undone) at 20°/s. SpinMath drag / zoom / stick; a click toggles pause / play with the badge (0.1 / 0.2 / 0.15 s) | new → 3490607771 |
| `…Showroom.Input` (new) | ContextActionService "Inkwave.Showroom" at priority **3090** (above the lobby's 3050, below the settings Back at 3100), all states **sunk**: R/X reload, F/Y inspect, V/D-pad up view, Q/E and LB/RB items, Esc/Backspace/B exit, RT fire. LMB fires through UserInputService (GUI clicks are processed, so they never fire). Pointers, wheel and pinch go to the views | new → 3047393029 |
| `…LobbyController.LobbyView` | New `Suspend()` / `Resume()`: unbinds / rebinds `InkwaveLobbyCamera` at Camera+2, turns `InkLobbyDepth` off and restores its exact Enabled, and ignores drag turning while suspended. A Start while suspended waits for Resume; Stop clears it. `GetState` gains `Suspended` and `CameraBound` | 14399810 → **1029617497** |
| `…CharacterVisualController` (main) | DisplayPuppet gains `PlayAction(action, data?)`, `SetAim(yaw?, pitch?)`, `SetWeapon(id?, skin?)`, `SetWeaponOffset(cf?)` and `GetAttachment(name)`. They work only while that handle is still on display (a released pooled puppet can't be touched). `SetWeaponOffset` turns the held gun's entries in the frame's BulkMoveTo about the gun's box centre: the whole model, decor included (stream A's note 3). Existing callers are unaffected | 2552693536 → **3181709457** |
| `ReplicatedStorage.Showroom` (new) | `Room` (built by `code/D/RoomBuilder.lua`) and `Splats` (5 ImageLabel templates) | built |
| `ServerStorage.Tests.Lobby.ShowroomRoom.spec` (new) | 37 tests | new → 3460752700 |
| Assets (uploaded) | grid tile `rbxassetid://124838445700230`, radial glow `rbxassetid://105424714755655`, studio-grey sky `rbxassetid://103790697582013` (`code/D/assets/*.png`) | |

`Shared.Characters.PuppetAnimator` was not changed: "Fire" and "AimStart"/"AimEnd" already exist, and Draw / Inspect /
Reload are aim + body + gun poses. WeaponController, ProjectileRenderer, FXController, AudioController, Puppet,
WeaponModels and the screens were not touched.

## The room (RoomBuilder, tuned by eye in Edit captures: `code/D/captures/`)
- Room space has its floor top at y 0 and looks down −Z. The walls / floor / ceiling form a 40 × 24 × 60 box (z −46…14) with a
  front wall, because the Front view looks back that way. A 4-stud grid Texture covers every inner face.
- The BackWall lightbox (turned 180° so its Front face faces the room) carries SurfaceGui `Logo` and SurfaceGui
  `Splats`. The logo is "INKWAVE" in FredokaOne over a radial glow; the place has no logo image. There is also a weak
  SurfaceLight.
- The KeyLight is a SpotLight on the character. **Tuning vs PLAN §4:**
  - FogStart/FogEnd 8/120 washed the whole room out, so they are now **20/200**.
  - The plan's on-screen colours need brighter albedos under the ambient-only light (Brightness 0): walls 68,70,90,
    floor 66,69,80, ceiling 42,45,58, back wall 196,202,210.
  - The lobby's blue sky reflected off the floor and metals, so a **grey StudioSky** replaces it while the room is
    open. EnvironmentSpecularScale stays 1, so the Koi gold still shines.
  - The preset values live as Room attributes and can be tuned without code.
- **All walls are CanCollide + CanQuery** (the plan said only the BackWall has CanQuery). ProjectileRenderer's
  WorldQuery uses RespectCanCollide, so otherwise test rounds would pass through. CanTouch is off everywhere.
- **Panel anchors:** PLAN §3's table puts the panels at y 0.5 with AnchorPoint 0.5,1 / 0.5,0. That would shrink them
  toward the centre. I anchor them at the screen edges (top 0.5,0 at y 0; bottom 0.5,1 at y 1), so the slit opens from
  the middle as in frame 02.
- **Callback timing:**
  - In: `OnCovered` at 0.12 s; the reveal runs 0.33–0.58 s; `OnOpened` at 0.58 s. The dark can be held up to 0.6 s
    longer while the room preloads.
  - Out: panels close, the line collapses, `OnCovered` at 0.30 s, `OnClosed` at 0.45 s.
  - A Close during the opening plays after the opening ends.

## Specs
- `TestRunner.RunDetailed({ Filter = "ShowroomRoom" })` → **37 passed, 0 failed**. Coverage:
  - transition timeline In / Out / reduced, line px, and the player's single cover and hold;
  - motions;
  - fire timing for every archetype, magazine, reloads and empty click;
  - splat pool / look / canvas mapping / sizes;
  - preset and restore plan;
  - wall aim point;
  - view cycle, FOV, glides, front orbit;
  - keys and priority;
  - badge timing;
  - barrel tips;
  - LobbyView Suspend / Resume.
- I ran only my own filter, per the rules. Nothing touches the UIKit Contracts / UiScreens counts: both ScreenGuis
  are created at run time under PlayerGui, not in `StarterGui.UI`.
- Edit-mode checks run once with FreshRequire (no playtest):
  - `Scene:Open()/Close()`: Lighting is identical afterwards (properties, Sky, Atmosphere, effects).
  - A synchronous `Open → SetItem → Item → Shoulder → Inspect/Reload/SetFiring/Celebrate → Close → Destroy` with fake
    CVC / LobbyView: callbacks fired once each, the room and sky were removed, and lighting was restored.
  - The turntable showed the Koi pistol (9 parts with decor).

## How to verify (lead's playtest)
1. Lobby → bundle card → Inspect.
   - TV-on: the screen dims, the lines meet, and the slit opens.
   - The room matches frame 03, with your avatar holding the Koi AK over the right shoulder.
   - The gun draws up from low right.
2. Move the mouse: the head and the raised gun follow the cursor point on the back wall.
3. Hold LMB (AK): 10 rounds/s with muzzle splash, shot sound and ink splats on the wall that fade after 3 s, at most
   30 on the wall. After 30 rounds it auto-reloads (1.6 s motion, ReloadStart/End cues).
4. Q/E or the tiles: the pistol draws in (Koi), one shot per click. R reloads, F inspects (turns left to show the
   side, flips the gun, camera dollies in), V cycles Front (drag orbits, wheel zooms) → Item. In Item, the gun turns
   on the turntable in profile; drag and zoom work, and a click shows the pause / play badge.
5. Esc / Backspace / B → ExitRequested → C closes. TV-off returns to the card with the lobby camera, its blur and
   lighting exactly as before.
6. Optional, all 7 guns through C's DevBridge: burst 3+pause, shotgun 8 pellets, sniper hold-to-charge with laser
   and beam, RPG rocket with fireball, big splat and shake.
7. Debug: `Showroom.describe(room)` returns phase, aim, triggers, gun (ammo / reloading), camera rig, turntable and
   splat count.

## Rollback
1. Push `code/D/before/{Showroom,LobbyView,CharacterVisualController}.lua` back with UpdateSourceAsync. Check the
   *after* checksums above first.
2. Delete the 10 children of `LobbyController.Showroom`, `ServerStorage.Tests.Lobby.ShowroomRoom.spec` and
   `ReplicatedStorage.Showroom`.
3. Rebuild the room any time with `loadstring(HttpService:GetAsync(".../D_RoomBuilder.lua"))().install()`.

## Open points / limits
- Not run live: the display puppet's new methods and the gun-pose hook in BulkMoveTo, the real input, and the
  transition at 60 fps. They need the client, so they wait for the lead's playtest. A Turf War playtest by another
  session showed no errors from the LobbyView or DisplayPuppet changes.
- **Escape:** Roblox opens its own menu on Esc. Backspace and B are the reliable exits.
- **Gamepad with a selected HUD object:** D-pad up (View) is sunk by the room, so it can't move the HUD selection
  upward. The left stick zooms in the Front / Item views.
- The InkGrenade has no WeaponConfig entry, so a grenade item would only be shown and never test-fired.

## REQUESTS
- **Stream C (screens):**
  1. If you want the reference's timing, start the HUD intro when the slit opens: about 0.21 s after `OnCovered`
     (e.g. `task.delay(0.21, …)`), not at `OnOpened` (0.58 s). The API has no reveal callback, and I kept the shape.
  2. Add `Showroom.describe(showroom)` to your DevBridge "Showroom.State" output for playtests.
  3. The touch FIRE button should call `SetFiring(true)` on press and `SetFiring(false)` on release or cancel.
  4. With gamepad selection on the HUD, D-pad up is the room's View key (sunk). Either don't preselect a HUD object
     in the room, or tell me to drop D-pad up.
- **Stream A (optional):** the measured barrel tips of the other five guns. Today I estimate them from `Grip.Muzzle`
  turned by the 16° yaw, which is within 0.07 studs of your AK / pistol tips.
- **Lead:**
  - Playtest per "How to verify".
  - No UIKit Contracts / UiScreens count changes are needed.
  - `Lobby/ShowroomRoom.spec` (37 tests) joins the suite.
