# SPAWN → match transition: 2026-10-10

## Current: the respawn's splat wipe on SPAWN (LIVE)

**Request:** "use the respawn splat for spawning into the match".

- `LobbyController.startSplatter`'s pcall now plays `SplatWipe.Play({ Color = inkColor(), Screen = InkSplatterScreen
  clone })` when the screen has `Screen.SplatWipe`. That is the same Client.UI.SplatWipe the respawn uses
  (MatchHud's RespawnFlow): the player's ink lands in five splats, then a splat-shaped hole blasts open with a
  white rim flash, at InkSplat.TimeScale 4 (1/4 speed).
- Without that frame it falls back to the old ink splatter.
- SplatWipe is required inside the function, because the top level is at Luau's 200-local limit.
- `inkColor()` is the team ink once deployed (else the paint owner's, else Common.LobbyInk).
- The hold is SplatWipe's default 0.12 s, the same as RespawnFlow.Hold.
- The handle is the same shape (Covered / Done / Release), so the deploy flow is unchanged:
  - covered at 1.2 s, then the camera cuts to the character;
  - CHARACTER_WAIT ≤ 1.5 s and CAMERA_SETTLE 0.35 s;
  - Release, then the 1.8 s reveal, then Entered.
- LobbyController checksum: 1153712393 → **1739596999** (+8 lines, 582–589).
  - Exact copy: `code/received/LobbyController.splatwipe.lua`.
  - The original is `code/received/LobbyController.before.lua`.
- Specs: Lobby 219 / 0 / 1, UIKit/SplatWipe 5 / 0, UIKit/InkSplatter 13 / 0.
- Playtest (LobbyController DevBridge `Action "Deploy"`, RenderStepped recorder), with no console errors:
  - the cover splats are in the team ink (orange #FF8A14 that round);
  - covered at 1.17 s;
  - the lobby screen left at 1.41 s;
  - the hole opened at 1.63 s;
  - clear and the screen restored at 2.52 s.
- Rollback: restore startSplatter's pcall body to the single `return UiScreens:PlaySplatter(...)` line (as in
  `.before.lua`).

## Earlier the same day: "SpawnCut" (REVERTED)

> **REVERTED (2026-10-10, user request):** "Remove the transition you just did for the loading into the match.
> Put the old one, if there isn't any then use [the respawn splatter]".
> - An old one existed: the lobby deploy ink splatter (InkSplatter via `UiScreens:PlaySplatter`). It is back.
> - LobbyController is byte-identical to before (checksum **1153712393**).
> - `Client.UI.SpawnCut`, `InkSplatterScreen.Screen.SpawnCut` and `Tests.UIKit.SpawnCut.spec` were deleted from
>   WIP.
> - Everything below describes what was built and removed. The sources are still in `build/` in case it's wanted
>   again: run `build_template.lua`, add the module and the spec, then add the 8 lines from
>   `code/received/LobbyController.after.lua`.

**Request:** "Under the WIP place create me a UI transition frame from when a user clicks Spawn to get
teleported to the gameplay. See Video reference of how it is set up, and do something similar/same."

The reference is `reference_video.mov`, a copy of the user's Desktop recording "Screen Recording 2026-10-10
at 4.37.20 PM.mov" (3.3 s, no audio). In another game, a click on a shop bundle cuts into a 3D inspect room
like an old TV switching on.

## Reference, measured frame by frame (t = 0 at the click, 2.495 s into the video)

The recording is effectively 30 fps (frames come in pairs), so each time is accurate to about ±0.017 s.
Frame sheets are in `reference_frames/`.

| t (s) | what happens |
|---|---|
| 0.00–0.11 | The whole screen fades to dark navy-black **#110E15** (17,14,21). It's fast at first (quad out). |
| 0.11–0.14 | Fully dark. |
| 0.14–0.215 | A thin **grey line** (~#B8B8BC, about 2 px at 1080p) runs in from **both side edges** along the screen's middle and meets in the centre (linear). |
| 0.205–0.29 | A **brighter white line** (~#F2F2F4, about 3 px) grows out of the centre to full width (quad out). |
| 0.29–0.33 | The full white line holds. |
| 0.33–0.60 | The line **splits in two**. The dark halves slide apart (quad in-out, 0.27 s), and the new view shows between them. It is cropped, not squashed. Each half's edge keeps a line that settles from white to grey. |
| 0.60 | Clear. |

## What was built (all in the WIP place)

| Instance | What |
|---|---|
| `StarterGui.UI.InkSplatterScreen.Screen.SpawnCut` (Frame, hidden, ZIndex 10) | **The transition frame.** Children: `Backdrop` (dark cover), `Top` / `Bottom` (the two dark halves, each with an `Edge` line), `LineLeft` / `LineRight` (grey sweep line), `Flash` (white line). All have AnchorPoint 0.5,0.5. Colours come from the frames. Line heights are pixels at 1080p and the code scales them to the screen. Attributes: `TimeScale` (1 = the video's speed, 2 = half speed), `CoverSound` (""), `RevealSound` ("UiOpen"), `Note`. Set `Visible` on it in Studio to see the "covered, line flashing" look. |
| `StarterPlayer.StarterPlayerScripts.Client.UI.SpawnCut` (ModuleScript) | The driver. It has the same handle as InkSplatter / SplatWipe / GooWipe (Covered, Done, Release, Cancel, IsCovered, IsDone, GetPhase, and StepAt for specs). It always waits for `Release` and releases itself after `MaxHold` (10 s), so the player is never left on a dark screen. Reduced motion is a plain fade in and out. It hides the splatter's splats while it plays and restores the template's look after. |
| `ServerStorage.Tests.UIKit.SpawnCut.spec` | 7 tests: the measured timeline, the driver on a detached clone of the live screen, Hold, MaxHold, TimeScale, reduced motion and the template's parts. |
| `LobbyController` (`startSplatter` only) | Inside the pcall: if `SpawnCut.Supports(InkSplatterScreen clone)`, it plays `SpawnCut.Play({ Screen = screen })`. Otherwise it plays the old ink splatter, unchanged. The require sits inside the function because LobbyController's top level is at Luau's 200-local limit. |

The flow is unchanged. SPAWN → RequestDeploy → the server answers Deployed → `startSplatter`. On `Covered`
(now 0.11 s) the camera cuts to the spawned character, the code waits for the character (CHARACTER_WAIT
1.5 s at most), then CAMERA_SETTLE 0.35 s, then `Release`. The lines and the split play next, and `Done`
fires `Entered`.

## Checksums ((h*31+byte) mod 2^32)

| Script | Before | After |
|---|---|---|
| Client.UI.SpawnCut | (new) | 1096406904 |
| Tests.UIKit.SpawnCut.spec | (new) | 3598531035 |
| Controllers.LobbyController | 1153712393 | 3454436537 (+8 lines; diff in `code/received/`) |

Local copies:
- `build/SpawnCut.lua`, `build/SpawnCut.spec.lua` and `build/build_template.lua` (it refuses to overwrite);
- `code/received/LobbyController.before.lua` / `.after.lua` (exact Studio bytes).

## Verified

- Specs: UIKit 123 passed / 0 failed / 1 skipped, and Lobby 219 / 0 / 1.
- Full suite: 4232 passed / 3 failed / 91 skipped. It took 492 s because Studio was throttled. The 3 failures
  don't involve this change:
  - Admin/AdminController and Lobby/LobbySpawnShine both pass when run alone (timing flakes under load).
  - Maps/TidewaterPlaza "TestingMap validates" fails on map content: a Cylinder Part has a PaintSurface.
- Edit-mode preview over a stand-in scene: `captures/preview/1_sweep.jpg`, `2_flash.jpg`, `3_open.jpg`. They
  match the reference's frames at 2.676 / 2.711 / 2.936.
- Playtest: LobbyController DevBridge `Action "Deploy"` with a RenderStepped recorder on the live clone.
  - dark at 0.22 s, with the character spawned under it;
  - lines at ~0.65 s;
  - halves apart at 0.79–0.94 s;
  - clear and the screen restored at 1.01 s;
  - no errors or warnings in the console.

  The Studio client ran at about 13 fps, so few in-between frames were sampled.
- `captures/preview/4_live_open_over_match.jpg` is a static pose of the halves over the real match and HUD.

## Rollback

- Delete `StarterGui.UI.InkSplatterScreen.Screen.SpawnCut`. LobbyController falls back to the ink splatter
  by itself.
- For a full removal, also restore `code/received/LobbyController.before.lua`'s startSplatter (the 8 lines)
  and delete Client.UI.SpawnCut and the spec.

## Notes / open

- The cut starts when the server confirms the deploy (the existing flow), not on the click itself. That's a
  round trip later, as the old splatter was.
- The dark hold is longer than the reference's 0.03 s: the character must spawn and the camera settles for
  0.35 s.
- Sounds: the reference has none. Cover is silent and the reveal plays "UiOpen". Change the frame's attributes
  ("" = none).
- A peer session ("Game loading screen") was editing LobbyController, UiScreens and AudioController at the
  same time. It was told the new LobbyController checksum and rebases onto it.
