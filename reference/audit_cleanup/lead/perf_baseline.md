# Baseline playtest perf (lead, 2026-11-12, fresh Studio restarted 13:05Z; Studio in front, swap ~5.8 GB)

Client capture "hud-lobby" (DiagnosticsController DevBridge Begin/Finish), lobby idle; the background rotation round
(CTF on TestingMap, bots) was running and UiScreens was still preloading 747 images (33 s) during the capture.

- 34.2 s, 861 frames (25.1 fps); frame ms avg 39.9 / p50 33.5 / p95 83.6 / p99 193.7 / max 422.1
- measured work 13.66 ms/frame avg (p50 10.5, p95 31.9)
- UIController.MatchHud: 2.541 ms/frame (63.89 ms/s), 1.00 calls/frame, max 81.9 ms, 860 calls  <- runs in the LOBBY
- UIController.Menus:     0.032 ms/frame (0.81 ms/s), max 0.76 ms
- PaintRenderer 4.06, CharacterVisualController 1.90, Recv.PaintSplatBatch 1.59, ProjectileRenderer 0.67,
  MapController 0.61, Recv.ShotsFired 0.58, SubSpecialController 0.53, FXController 0.31, WeaponController 0.22 ms/frame

Boot (this session): server 40 units in 1563 ms; client 40 units in 1437 ms; UiScreens bound 27 screens in 21.2 s
(audit: 5.7-8.1 s; Studio was swapping); LoadingScreen V2 done at 31.6 s ("Pictures timed out" at 30.8 s);
preload 747 assets in 33.0 s, 0 failed. Console: 0 script errors. Failed assets: 106704634675254 (Party Remove icon,
known) x3 and 203785492 ("Asset type does not match requested type") x3 - new, not in the audit.

Client capture "hud-match" (bot duel Duels1v1 on Starter1v1, HUD up, standing still), 13:34:08Z + 21.6 s:
- 902 frames (41.7 fps); frame ms avg 24.3 / p50 18.7 / p95 47.1 / p99 72.6 / max 344.3
- measured work 6.525 ms/frame avg (p50 5.49, p95 13.46)
- UIController.MatchHud: 3.210 ms/frame (133.89 ms/s), 1.00 calls/frame, max 75.8 ms   <- half of all measured client work
- UIController.Menus:     0.029 ms/frame (1.19 ms/s), max 2.04 ms
- PaintRenderer 1.05, CharacterVisualController 0.55, ProjectileRenderer 0.34, CameraController 0.29, WeaponController 0.20,
  FXController 0.17, MapController 0.17, MovementController 0.12 ms/frame; RenderStepMs avg 1.58
- memory: TotalMb 5124 (Studio), LuaHeapMb 959, GuiMb 223.5, InstanceCount ~88.3k; PaintRenderer fallback=0 pages=2
- PlayerGui instances 17,827 (audit: 19,240 at match start); "Droplet" frames 64 (SplatWipe fix already live)
- Console over the whole run (boot, lobby, duel, results): 0 script errors.
